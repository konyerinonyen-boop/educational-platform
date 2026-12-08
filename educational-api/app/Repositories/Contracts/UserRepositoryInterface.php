<?php

namespace App\Repositories\Contracts;

use App\Models\StudentProfile;
use App\Models\User;

interface UserRepositoryInterface
{
    public function findByEmail(string $email): ?User;

    public function findById(int $id): ?User;

    public function findByPhone(string $phone): ?User;

    /** @param array{name: string, first_name: string, last_name: string, email: string, phone: string|null, password: string} $attributes */
    public function create(array $attributes): User;

    public function save(User $user): bool;

    public function createStudentProfile(User $user): StudentProfile;

    public function assignStudentRole(User $user): void;

    public function findWithAuthenticationRelations(int $id): ?User;

    public function revokeCurrentToken(User $user): void;
}
