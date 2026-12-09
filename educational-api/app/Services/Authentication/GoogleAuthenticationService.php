<?php

namespace App\Services\Authentication;

use App\Models\SocialAccount;
use App\Models\User;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

class GoogleAuthenticationService
{
    /**
     * @param  array{sub: string, email: string, email_verified: true, name: string}  $identity
     */
    public function findOrCreateUser(array $identity): ?User
    {
        try {
            return DB::transaction(function () use ($identity): ?User {
                $socialAccount = SocialAccount::query()
                    ->with('user')
                    ->where('provider', 'google')
                    ->where('provider_user_id', $identity['sub'])
                    ->lockForUpdate()
                    ->first();

                if ($socialAccount !== null) {
                    return $socialAccount->user;
                }

                if (User::query()->where('email', $identity['email'])->lockForUpdate()->exists()) {
                    return null;
                }

                [$firstName, $lastName] = $this->nameParts($identity['name'], $identity['email']);
                $user = User::query()->create([
                    'name' => trim($firstName.' '.$lastName),
                    'first_name' => $firstName,
                    'last_name' => $lastName,
                    'email' => $identity['email'],
                    'password' => null,
                    'status' => 'active',
                ]);
                $user->forceFill(['email_verified_at' => now()])->save();

                $user->socialAccounts()->create([
                    'provider' => 'google',
                    'provider_user_id' => $identity['sub'],
                    'email' => $identity['email'],
                ]);

                return $user;
            }, attempts: 3);
        } catch (UniqueConstraintViolationException $exception) {
            $socialAccount = SocialAccount::query()
                ->with('user')
                ->where('provider', 'google')
                ->where('provider_user_id', $identity['sub'])
                ->first();

            if ($socialAccount?->user !== null) {
                return $socialAccount->user;
            }

            if (User::query()->where('email', $identity['email'])->exists()) {
                return null;
            }

            throw $exception;
        }
    }

    /**
     * @param  array{sub: string, email: string, email_verified: true, name: string}  $identity
     */
    public function linkToUser(User $user, array $identity): bool
    {
        try {
            return DB::transaction(function () use ($identity, $user): bool {
                $socialAccount = SocialAccount::query()
                    ->where('provider', 'google')
                    ->where('provider_user_id', $identity['sub'])
                    ->lockForUpdate()
                    ->first();

                if ($socialAccount !== null) {
                    return $socialAccount->user_id === $user->getKey();
                }

                if ($user->socialAccounts()->where('provider', 'google')->lockForUpdate()->exists()) {
                    return false;
                }

                $user->socialAccounts()->create([
                    'provider' => 'google',
                    'provider_user_id' => $identity['sub'],
                    'email' => $identity['email'],
                ]);

                if ($user->email === $identity['email'] && ! $user->hasVerifiedEmail()) {
                    $user->forceFill(['email_verified_at' => now()])->save();
                }

                return true;
            }, attempts: 3);
        } catch (UniqueConstraintViolationException) {
            return SocialAccount::query()
                ->where('provider', 'google')
                ->where('provider_user_id', $identity['sub'])
                ->where('user_id', $user->getKey())
                ->exists();
        }
    }

    /**
     * @return array{0: string, 1: string}
     */
    private function nameParts(string $name, string $email): array
    {
        $parts = preg_split('/\s+/', trim($name), 2) ?: [];
        $firstName = mb_substr($parts[0] ?? Str::before($email, '@'), 0, 255);
        $lastName = mb_substr($parts[1] ?? '', 0, 255);

        return [$firstName, $lastName];
    }
}
