<?php

namespace App\Repositories\Eloquent;

use App\Models\StudentProfile;
use App\Models\User;
use App\Repositories\Contracts\UserRepositoryInterface;
use Laravel\Sanctum\PersonalAccessToken;

class EloquentUserRepository implements UserRepositoryInterface
{
    public function findByEmail(string $email): ?User
    {
        return User::query()->where('email', $email)->first();
    }

    public function findById(int $id): ?User
    {
        return User::query()->find($id);
    }

    public function findByPhone(string $phone): ?User
    {
        return User::query()->where('phone', $phone)->first();
    }

    /** @param array{name: string, first_name: string, last_name: string, email: string, phone: string|null, password: string} $attributes */
    public function create(array $attributes): User
    {
        return User::query()->create($attributes);
    }

    public function save(User $user): bool
    {
        return $user->save();
    }

    public function createStudentProfile(User $user): StudentProfile
    {
        return $user->studentProfile()->create();
    }

    public function assignStudentRole(User $user): void
    {
        $user->assignRole('student');
    }

    public function findWithAuthenticationRelations(int $id): ?User
    {
        return User::query()
            ->with(['roles', 'studentProfile', 'teacherProfile'])
            ->find($id);
    }

    public function revokeCurrentToken(User $user): void
    {
        $currentAccessToken = $user->currentAccessToken();

        if ($currentAccessToken instanceof PersonalAccessToken) {
            $currentAccessToken->delete();
        }
    }
}
