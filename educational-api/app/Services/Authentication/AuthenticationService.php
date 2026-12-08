<?php

namespace App\Services\Authentication;

use App\Exceptions\Authentication\InactiveAccountException;
use App\Exceptions\Authentication\InvalidCredentialsException;
use App\Exceptions\Authentication\InvalidVerificationLinkException;
use App\Models\User;
use App\Repositories\Contracts\UserRepositoryInterface;
use Illuminate\Auth\Events\Verified;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Laravel\Sanctum\NewAccessToken;
use LogicException;

class AuthenticationService
{
    public function __construct(private readonly UserRepositoryInterface $users) {}

    /** @param array{first_name: string, last_name: string, email: string, password: string, phone?: string|null} $attributes */
    public function register(array $attributes): User
    {
        $firstName = $attributes['first_name'];
        $lastName = $attributes['last_name'];

        $user = DB::transaction(function () use ($attributes, $firstName, $lastName): User {
            $user = $this->users->create([
                'name' => trim($firstName.' '.$lastName),
                'first_name' => $firstName,
                'last_name' => $lastName,
                'email' => $attributes['email'],
                'phone' => $attributes['phone'] ?? null,
                'password' => Hash::make($attributes['password']),
            ]);

            $this->users->createStudentProfile($user);
            $user->assignRole('student');

            return $this->users->findWithAuthenticationRelations($user->getKey())
                ?? throw new LogicException('The newly registered user could not be reloaded.');
        });

        $this->sendVerificationNotification($user);

        return $user;
    }

    public function authenticate(string $email, string $password): User
    {
        $user = $this->users->findByEmail($email);

        if ($user === null || ! is_string($user->password) || ! Hash::check($password, $user->password)) {
            throw new InvalidCredentialsException('The provided credentials are incorrect.');
        }

        if ($user->status !== 'active') {
            throw new InactiveAccountException('This account is not active.');
        }

        return $this->users->findWithAuthenticationRelations($user->getKey()) ?? $user;
    }

    public function issueToken(User $user, string $tokenName = 'auth-token'): NewAccessToken
    {
        return $user->createToken($tokenName);
    }

    public function revokeCurrentToken(User $user): void
    {
        $this->users->revokeCurrentToken($user);
    }

    public function getAuthenticatedUser(User $user): User
    {
        return $this->users->findWithAuthenticationRelations($user->getKey()) ?? $user;
    }

    public function sendVerificationNotification(User $user): bool
    {
        if ($user->hasVerifiedEmail()) {
            return false;
        }

        $user->sendEmailVerificationNotification();

        return true;
    }

    public function verifyEmail(int $id, string $hash): User
    {
        $user = $this->users->findById($id);

        if ($user === null || ! hash_equals(sha1($user->getEmailForVerification()), $hash)) {
            throw new InvalidVerificationLinkException('The verification link is invalid.');
        }

        if ($this->users->markEmailVerifiedIfUnverified($user)) {
            $user->forceFill(['email_verified_at' => now()]);
            event(new Verified($user));
        }

        return $this->getAuthenticatedUser($user);
    }
}
