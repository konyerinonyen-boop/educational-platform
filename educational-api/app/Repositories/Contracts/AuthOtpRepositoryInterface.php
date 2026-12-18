<?php

namespace App\Repositories\Contracts;

use App\Models\AuthOtpCode;
use App\Models\User;

interface AuthOtpRepositoryInterface
{
    public function lockLatestForEmail(string $email, string $purpose): ?AuthOtpCode;
    public function lockLatestForUser(User $user, string $purpose): ?AuthOtpCode;
    public function create(array $attributes): AuthOtpCode;
    public function invalidateActive(string $email, string $purpose): void;
    public function incrementAttempts(AuthOtpCode $otp): void;
    public function consume(AuthOtpCode $otp): void;
    public function wasRecentlySent(string $email, string $purpose, int $seconds): bool;
}
