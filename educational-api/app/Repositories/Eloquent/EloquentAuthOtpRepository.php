<?php

namespace App\Repositories\Eloquent;

use App\Models\AuthOtpCode;
use App\Models\User;
use App\Repositories\Contracts\AuthOtpRepositoryInterface;

class EloquentAuthOtpRepository implements AuthOtpRepositoryInterface
{
    public function latestUsable(string $email, string $purpose): ?AuthOtpCode
    {
        return AuthOtpCode::query()
            ->where('email', $email)
            ->where('purpose', $purpose)
            ->whereNull('consumed_at')
            ->where('expires_at', '>', now())
            ->latest('id')
            ->first();
    }

    public function latestForUser(User $user, string $purpose): ?AuthOtpCode
    {
        return AuthOtpCode::query()
            ->where('user_id', $user->getKey())
            ->where('purpose', $purpose)
            ->whereNull('consumed_at')
            ->where('expires_at', '>', now())
            ->latest('id')
            ->first();
    }

    public function create(array $attributes): AuthOtpCode
    {
        return AuthOtpCode::query()->create($attributes);
    }

    public function invalidateActive(string $email, string $purpose): void
    {
        AuthOtpCode::query()
            ->where('email', $email)
            ->where('purpose', $purpose)
            ->whereNull('consumed_at')
            ->update(['consumed_at' => now()]);
    }

    public function incrementAttempts(AuthOtpCode $otp): void
    {
        $otp->increment('attempts');
        $otp->refresh();
    }

    public function consume(AuthOtpCode $otp): void
    {
        $otp->forceFill(['consumed_at' => now()])->save();
    }

    public function wasRecentlySent(string $email, string $purpose, int $seconds): bool
    {
        return AuthOtpCode::query()
            ->where('email', $email)
            ->where('purpose', $purpose)
            ->where('created_at', '>', now()->subSeconds($seconds))
            ->exists();
    }
}
