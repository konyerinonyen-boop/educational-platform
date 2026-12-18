<?php

namespace App\Repositories\Eloquent;

use App\Models\AuthOtpCode;
use App\Models\User;
use App\Repositories\Contracts\AuthOtpRepositoryInterface;

class EloquentAuthOtpRepository implements AuthOtpRepositoryInterface
{
    public function lockLatestForEmail(string $email, string $purpose): ?AuthOtpCode
    {
        return AuthOtpCode::query()->where('email', $email)->where('purpose', $purpose)
            ->whereNull('consumed_at')->latest('id')->lockForUpdate()->first();
    }

    public function lockLatestForUser(User $user, string $purpose): ?AuthOtpCode
    {
        return AuthOtpCode::query()->where('user_id', $user->getKey())->where('purpose', $purpose)
            ->whereNull('consumed_at')->latest('id')->lockForUpdate()->first();
    }

    public function create(array $attributes): AuthOtpCode
    {
        return AuthOtpCode::query()->create($attributes);
    }

    public function invalidateActive(string $email, string $purpose): void
    {
        AuthOtpCode::query()->where('email', $email)->where('purpose', $purpose)
            ->whereNull('consumed_at')->update(['consumed_at' => now()]);
    }

    public function incrementAttempts(AuthOtpCode $otp): void
    {
        AuthOtpCode::query()->whereKey($otp->getKey())->increment('attempts');
        $otp->refresh();
    }

    public function consume(AuthOtpCode $otp): void
    {
        AuthOtpCode::query()->whereKey($otp->getKey())->whereNull('consumed_at')
            ->update(['consumed_at' => now()]);
    }

    public function wasRecentlySent(string $email, string $purpose, int $seconds): bool
    {
        return AuthOtpCode::query()->where('email', $email)->where('purpose', $purpose)
            ->where('created_at', '>', now()->subSeconds($seconds))->exists();
    }
}
