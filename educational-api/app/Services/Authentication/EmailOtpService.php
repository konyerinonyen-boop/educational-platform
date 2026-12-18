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
    private const TTL_MINUTES = 10;
    private const RESEND_SECONDS = 60;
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

    public function resendVerificationCode(User $user): void
    {
        if ($user->hasVerifiedEmail()) {
            throw ValidationException::withMessages(['email' => 'This email address is already verified.']);
        }
        $this->issueCode($user, self::VERIFICATION);
    }

    public function verifyEmailCode(User $authenticatedUser, string $code): void
    {
        $valid = DB::transaction(function () use ($authenticatedUser, $code): bool {
            $user = User::query()->lockForUpdate()->findOrFail($authenticatedUser->getKey());
            if ($user->hasVerifiedEmail()) {
                return true;
            }
            $otp = $this->otps->lockLatestForUser($user, self::VERIFICATION);
            if (! $this->validateOtpAndConsume($otp, $code)) {
                return false;
            }
            $user->forceFill(['email_verified_at' => now()])->save();
            DB::afterCommit(fn () => event(new Verified($user)));
            return true;
        });

        if (! $valid) {
            throw ValidationException::withMessages([
                'code' => 'The verification code is invalid, expired, or has reached its attempt limit.',
            ]);
        }
    }

    public function requestPasswordResetCode(string $email): void
    {
        $user = $this->users->findByEmail(mb_strtolower(trim($email)));
        if ($user === null || ! is_string($user->password) || $user->password === '') {
            return; // Generic response prevents account enumeration.
        }
        $this->issueCode($user, self::PASSWORD_RESET);
    }

    public function resetPassword(string $email, string $code, string $password): void
    {
        $email = mb_strtolower(trim($email));
        $valid = DB::transaction(function () use ($email, $code, $password): bool {
            $user = User::query()->where('email', $email)->lockForUpdate()->first();
            if ($user === null || ! is_string($user->password) || $user->password === '') {
                return false;
            }
            $otp = $this->otps->lockLatestForEmail($email, self::PASSWORD_RESET);
            if (! $this->validateOtpAndConsume($otp, $code)) {
                return false;
            }
            $user->forceFill([
                'password' => Hash::make($password),
                'remember_token' => Str::random(60),
            ])->save();
            $user->tokens()->delete();
            DB::afterCommit(fn () => event(new PasswordReset($user)));
            return true;
        });

        if (! $valid) {
            throw ValidationException::withMessages([
                'code' => 'The password reset code is invalid, expired, or has reached its attempt limit.',
            ]);
        }
    }

    private function issueCode(User $user, string $purpose): void
    {
        $code = (string) random_int(100000, 999999);
        $email = mb_strtolower(trim($user->email));

        DB::transaction(function () use ($user, $email, $purpose, $code): void {
            // Locking the user row serializes even the first OTP issuance.
            $lockedUser = User::query()->lockForUpdate()->findOrFail($user->getKey());

            if ($this->otps->wasRecentlySent($email, $purpose, self::RESEND_SECONDS)) {
                throw ValidationException::withMessages([
                    'email' => 'Please wait 60 seconds before requesting another code.',
                ]);
            }

            $this->otps->invalidateActive($email, $purpose);
            $this->otps->create([
                'user_id' => $lockedUser->getKey(),
                'email' => $email,
                'purpose' => $purpose,
                'code_hash' => hash_hmac('sha256', $code, (string) config('app.key')),
                'attempts' => 0,
                'expires_at' => now()->addMinutes(self::TTL_MINUTES),
                'last_sent_at' => now(),
            ]);
            DB::afterCommit(fn () => $lockedUser->notify(new AuthOtpCodeNotification($code, $purpose)));
        });
    }

    private function validateOtpAndConsume(?AuthOtpCode $otp, string $code): bool
    {
        if ($otp === null || ! $otp->isUsable()) {
            return false;
        }
        if (! preg_match('/^\d{6}$/', $code)
            || ! hash_equals($otp->code_hash, hash_hmac('sha256', $code, (string) config('app.key')))) {
            $this->otps->incrementAttempts($otp);
            return false; // Transaction commits the attempt before caller throws.
        }
        $this->otps->consume($otp);
        return true;
    }
}
