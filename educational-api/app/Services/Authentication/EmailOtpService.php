<?php

namespace App\Services\Authentication;

use App\Models\AuthOtpCode;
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

        // Do not reveal whether an account exists.
        if (
            $user === null ||
            ! is_string($user->password) ||
            $user->password === ''
        ) {
            return;
        }

        $this->issueCode($user, self::PASSWORD_RESET);
    }

    public function resetPassword(
        string $email,
        string $code,
        string $password
    ): void {
        DB::transaction(function () use (
            $email,
            $code,
            $password
        ): void {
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

            $user->forceFill([
                'password' => Hash::make($password),
                'remember_token' => Str::random(60),
            ])->save();

            // Invalidate every existing device session.
            $user->tokens()->delete();

            event(new PasswordReset($user));
        });
    }

    private function issueCode(User $user, string $purpose): void
    {
        $email = mb_strtolower(trim($user->email));

        if ($this->otps->wasRecentlySent(
            $email,
            $purpose,
            self::RESEND_COOLDOWN_SECONDS
        )) {
            throw ValidationException::withMessages([
                'email' => 'Please wait 60 seconds before requesting another code.',
            ]);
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

        // Notification is dispatched after the database transaction commits.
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
