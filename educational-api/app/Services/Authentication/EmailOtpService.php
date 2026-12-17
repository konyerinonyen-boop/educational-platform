<?php

namespace App\Services\Authentication;

use App\Models\User;
use App\Notifications\AuthOtpCodeNotification;
use App\Repositories\Contracts\AuthOtpRepositoryInterface;
use App\Repositories\Contracts\UserRepositoryInterface;
use Illuminate\Auth\Events\PasswordReset;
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

    public function verifyEmailCode(User $user, string $code): void
    {
        $otp = $this->otps->latestForUser($user, self::VERIFICATION);

        if (! $this->matches($otp, $code)) {
            throw ValidationException::withMessages([
                'code' => 'The verification code is invalid or has expired.',
            ]);
        }

        DB::transaction(function () use ($otp, $user): void {
            $this->otps->consume($otp);

            if (! $user->hasVerifiedEmail()) {
                $user->forceFill(['email_verified_at' => now()])->save();
            }
        });
    }

    public function resendVerificationCode(User $user): void
    {
        if ($user->hasVerifiedEmail()) {
            throw ValidationException::withMessages([
                'email' => 'This email address is already verified.',
            ]);
        }

        $this->issueCode($user, self::VERIFICATION);
    }

    /**
     * Always returns normally for unknown email addresses to avoid account enumeration.
     */
    public function requestPasswordResetCode(string $email): void
    {
        $user = $this->users->findByEmail($email);

        if ($user === null || ! is_string($user->password) || $user->password === '') {
            return;
        }

        $this->issueCode($user, self::PASSWORD_RESET);
    }

    public function verifyPasswordResetCode(string $email, string $code): void
    {
        $otp = $this->otps->latestUsable($email, self::PASSWORD_RESET);

        if (! $this->matches($otp, $code)) {
            throw ValidationException::withMessages([
                'code' => 'The password reset code is invalid or has expired.',
            ]);
        }
    }

    public function resetPassword(string $email, string $code, string $password): void
    {
        $otp = $this->otps->latestUsable($email, self::PASSWORD_RESET);

        if (! $this->matches($otp, $code)) {
            throw ValidationException::withMessages([
                'code' => 'The password reset code is invalid or has expired.',
            ]);
        }

        $user = $this->users->findByEmail($email);

        if ($user === null) {
            throw ValidationException::withMessages([
                'code' => 'The password reset code is invalid or has expired.',
            ]);
        }

        DB::transaction(function () use ($otp, $user, $password): void {
            $this->otps->consume($otp);

            $user->forceFill([
                'password' => Hash::make($password),
                'remember_token' => Str::random(60),
            ])->save();

            // Revoke every existing device/session token after a successful reset.
            $user->tokens()->delete();

            event(new PasswordReset($user));
        });
    }

    private function issueCode(User $user, string $purpose): void
    {
        $email = mb_strtolower(trim($user->email));

        if ($this->otps->wasRecentlySent($email, $purpose, self::RESEND_COOLDOWN_SECONDS)) {
            throw ValidationException::withMessages([
                'email' => 'Please wait 60 seconds before requesting another code.',
            ]);
        }

        $code = (string) random_int(100000, 999999);

        DB::transaction(function () use ($email, $purpose, $user, $code): void {
            $this->otps->invalidateActive($email, $purpose);

            $this->otps->create([
                'user_id' => $user->getKey(),
                'email' => $email,
                'purpose' => $purpose,
                'code_hash' => hash_hmac('sha256', $code, (string) config('app.key')),
                'attempts' => 0,
                'expires_at' => now()->addMinutes(self::CODE_TTL_MINUTES),
                'last_sent_at' => now(),
            ]);
        });

        $user->notify(new AuthOtpCodeNotification($code, $purpose));
    }

    private function matches(?\App\Models\AuthOtpCode $otp, string $code): bool
    {
        if ($otp === null || ! $otp->isUsable() || ! preg_match('/^\d{6}$/', $code)) {
            if ($otp !== null && $otp->isUsable()) {
                $this->otps->incrementAttempts($otp);
            }

            return false;
        }

        if (! hash_equals($otp->code_hash, hash_hmac('sha256', $code, (string) config('app.key')))) {
            $this->otps->incrementAttempts($otp);

            return false;
        }

        return true;
    }
}
