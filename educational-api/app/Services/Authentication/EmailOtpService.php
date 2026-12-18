<?php

namespace App\Services\Authentication;

use App\Models\AuthOtpCode;
use App\Models\PasswordResetGrant;
use App\Models\User;
use App\Notifications\AuthOtpCodeNotification;
use App\Repositories\Contracts\AuthOtpRepositoryInterface;
use App\Repositories\Contracts\UserRepositoryInterface;
use Illuminate\Auth\Events\PasswordReset;
use Illuminate\Auth\Events\Verified;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

class EmailOtpService
{
    private const VERIFICATION = 'email_verification';
    private const PASSWORD_RESET = 'password_reset';

    private const CODE_TTL_MINUTES = 10;
    private const RESET_GRANT_TTL_MINUTES = 10;
    private const RESEND_COOLDOWN_SECONDS = 60;
    private const MAX_ATTEMPTS = 5;

    public function __construct(
        private readonly AuthOtpRepositoryInterface $otps,
        private readonly UserRepositoryInterface $users,
    ) {}

    public function sendVerificationCode(User $user): bool
    {
        if ($user->hasVerifiedEmail()) {
            return false;
        }

        $this->issueCode($user, self::VERIFICATION);

        return true;
    }

    public function resendVerificationCode(User $user): bool
    {
        if ($user->hasVerifiedEmail()) {
            return false;
        }

        $this->issueCode($user, self::VERIFICATION);

        return true;
    }

    public function verifyEmailCode(User $user, string $code): void
    {
        DB::transaction(function () use ($user, $code): void {
            $otp = $this->otps->lockLatestForUser(
                $user,
                self::VERIFICATION
            );

            if (! $this->isValidCode($otp, $code)) {
                $this->recordFailure($otp);
                $this->invalidCode();
            }

            $this->otps->consume($otp);

            $lockedUser = User::query()
                ->lockForUpdate()
                ->findOrFail($user->getKey());

            if (! $lockedUser->hasVerifiedEmail()) {
                $lockedUser->forceFill([
                    'email_verified_at' => now(),
                ])->save();

                event(new Verified($lockedUser));
            }
        });
    }

    public function requestPasswordResetCode(string $email): void
    {
        $email = mb_strtolower(trim($email));
        $user = $this->users->findByEmail($email);

        // Keep the public response identical for unknown accounts.
        if (
            $user === null ||
            ! is_string($user->password) ||
            $user->password === ''
        ) {
            return;
        }

        $this->issueCode($user, self::PASSWORD_RESET);
    }

    /**
     * Verify the password-reset OTP and issue a short-lived grant.
     *
     * The plain token is returned only once. Only its SHA-256 hash is stored.
     */
    public function verifyPasswordResetCode(
        string $email,
        string $code
    ): string {
        return DB::transaction(function () use ($email, $code): string {
            $email = mb_strtolower(trim($email));

            $otp = $this->otps->lockLatestForEmail(
                $email,
                self::PASSWORD_RESET
            );

            if (! $this->isValidCode($otp, $code)) {
                $this->recordFailure($otp);
                $this->invalidCode();
            }

            $user = $this->users->findByEmail($email);

            if ($user === null) {
                $this->invalidCode();
            }

            $user = User::query()
                ->lockForUpdate()
                ->findOrFail($user->getKey());

            $this->otps->consume($otp);

            // Invalidate any previous unused reset grants.
            PasswordResetGrant::query()
                ->where('user_id', $user->getKey())
                ->whereNull('consumed_at')
                ->update(['consumed_at' => now()]);

            $plainToken = Str::random(64);

            PasswordResetGrant::query()->create([
                'user_id' => $user->getKey(),
                'email' => $email,
                'token_hash' => hash('sha256', $plainToken),
                'expires_at' => now()->addMinutes(
                    self::RESET_GRANT_TTL_MINUTES
                ),
            ]);

            return $plainToken;
        });
    }

    /**
     * Complete password recovery using the one-time reset grant.
     */
    public function resetPasswordWithGrant(
        string $email,
        string $resetToken,
        string $password
    ): void {
        DB::transaction(function () use (
            $email,
            $resetToken,
            $password
        ): void {
            $email = mb_strtolower(trim($email));

            $grant = PasswordResetGrant::query()
                ->where('email', $email)
                ->where('token_hash', hash('sha256', $resetToken))
                ->whereNull('consumed_at')
                ->lockForUpdate()
                ->first();

            if ($grant === null || ! $grant->isUsable()) {
                throw ValidationException::withMessages([
                    'reset_token' => 'Your password-reset authorization is invalid or has expired. Please verify your email again.',
                ]);
            }

            $user = User::query()
                ->lockForUpdate()
                ->find($grant->user_id);

            if ($user === null) {
                throw ValidationException::withMessages([
                    'reset_token' => 'Your password-reset authorization is invalid or has expired. Please verify your email again.',
                ]);
            }

            // Consume before changing the password, within the same transaction.
            $grant->forceFill([
                'consumed_at' => now(),
            ])->save();

            $user->forceFill([
                'password' => Hash::make($password),
                'remember_token' => Str::random(60),
            ])->save();

            // Revoke every existing device session.
            $user->tokens()->delete();

            // Invalidate any other outstanding grants for this account.
            PasswordResetGrant::query()
                ->where('user_id', $user->getKey())
                ->whereNull('consumed_at')
                ->update(['consumed_at' => now()]);

            event(new PasswordReset($user));
        });
    }

    private function issueCode(User $user, string $purpose): void
    {
        $email = mb_strtolower(trim($user->email));

        // Silently enforce cooldown. Do not expose account existence.
        if ($this->otps->wasRecentlySent(
            $email,
            $purpose,
            self::RESEND_COOLDOWN_SECONDS
        )) {
            return;
        }

        $code = (string) random_int(100000, 999999);

        DB::transaction(function () use (
            $email,
            $purpose,
            $user,
            $code
        ): void {
            $this->otps->invalidateActive($email, $purpose);

            $this->otps->create([
                'user_id' => $user->getKey(),
                'email' => $email,
                'purpose' => $purpose,
                'code_hash' => hash_hmac(
                    'sha256',
                    $code,
                    (string) config('app.key')
                ),
                'attempts' => 0,
                'expires_at' => now()->addMinutes(
                    self::CODE_TTL_MINUTES
                ),
                'last_sent_at' => now(),
            ]);
        });

        DB::afterCommit(function () use ($user, $code, $purpose): void {
            $user->notify(
                new AuthOtpCodeNotification($code, $purpose)
            );
        });
    }

    private function isValidCode(
        ?AuthOtpCode $otp,
        string $code
    ): bool {
        if (
            $otp === null ||
            ! $otp->isUsable() ||
            ! preg_match('/^\d{6}$/', $code)
        ) {
            return false;
        }

        $expected = hash_hmac(
            'sha256',
            $code,
            (string) config('app.key')
        );

        return hash_equals($otp->code_hash, $expected);
    }

    private function recordFailure(?AuthOtpCode $otp): void
    {
        if (
            $otp !== null &&
            $otp->consumed_at === null &&
            $otp->expires_at?->isFuture() &&
            $otp->attempts < self::MAX_ATTEMPTS
        ) {
            $this->otps->incrementAttempts($otp);
        }
    }

    private function invalidCode(): never
    {
        throw ValidationException::withMessages([
            'code' => 'The code is invalid or has expired. Request a new code and try again.',
        ]);
    }
}
