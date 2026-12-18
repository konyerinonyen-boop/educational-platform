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

    /** @param array{name: string, first_name: string, last_name: string, email: string, phone: string|null, password: string} $attributes */
    public function create(array $attributes): User
    {
        return User::query()->create($attributes);
    }

    public function createStudentProfile(User $user): StudentProfile
    {
        return $user->studentProfile()->create();
    }

    public function findWithAuthenticationRelations(int $id): ?User
    {
        return User::query()
            ->with([
                'roles',
                'studentProfile',
                'teacherProfile',
                'professionProfile.primaryProfession',
                'professionProfile.professions',
                'professionProfile.qualifications',
                'professionProfile.workExperiences',
                'socialAccounts',
                'ownedTutorials',
                'tutorialMemberships.tutorial',
                'tutorialEmployments.tutorial',
            ])
            ->find($id);
    }

    public function revokeCurrentToken(User $user): void
    {
        $currentAccessToken = $user->currentAccessToken();

        if ($currentAccessToken instanceof PersonalAccessToken) {
            $currentAccessToken->delete();
        }
    }

    public function markEmailVerifiedIfUnverified(User $user): bool
    {
        return User::query()
            ->whereKey($user->getKey())
            ->whereNull('email_verified_at')
            ->update(['email_verified_at' => now()]) === 1;
    }
}
