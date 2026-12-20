<?php

namespace App\Services\Authentication;

use App\Exceptions\Authentication\InactiveAccountException;
use App\Models\SocialAccount;
use App\Models\User;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Symfony\Component\HttpKernel\Exception\ConflictHttpException;

class GoogleAuthenticationService
{
    public function __construct(
        private readonly GoogleIdTokenVerifier $verifier,
        private readonly AuthenticationService $authentication,
    ) {}

    /**
     * Verify a Google ID token and sign the user in.
     *
     * @return array{
     *     identity: array{sub: string, email: string, email_verified: true, name: string},
     *     user: User
     * }|null
     */
    public function signIn(string $idToken): ?array
    {
        try {
            $identity = $this->verifier->verify($idToken);
        } catch (\RuntimeException) {
            return null;
        }

        $user = $this->findOrCreateUser($identity);

        if ($user === null) {
            throw new ConflictHttpException(
                'An account already exists with this Google email address. Sign in using your existing account and link Google from your account settings.'
            );
        }

        if ($user->status !== 'active') {
            throw new InactiveAccountException(
                'This account is not active.'
            );
        }

        return [
            'identity' => $identity,
            'user' => $user,
        ];
    }

    /**
     * Verify a Google ID token and link it to an authenticated user.
     *
     * @return array{
     *     identity: array{sub: string, email: string, email_verified: true, name: string},
     *     user: User
     * }|null
     */
    public function link(User $user, string $idToken): ?array
    {
        if ($user->status !== 'active') {
            throw new InactiveAccountException(
                'This account is not active.'
            );
        }

        try {
            $identity = $this->verifier->verify($idToken);
        } catch (\RuntimeException) {
            return null;
        }

        if (! $this->linkToUser($user, $identity)) {
            throw new ConflictHttpException(
                'This Google account is already linked to another account, or this user already has a different Google account linked.'
            );
        }

        return [
            'identity' => $identity,
            'user' => $user,
        ];
    }

    /**
     * Find an existing Google account or create a new user.
     *
     * An existing email/password account is deliberately not linked
     * automatically. The user must authenticate first and explicitly
     * link their Google account.
     *
     * @param array{sub: string, email: string, email_verified: true, name: string} $identity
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

                $existingUser = User::query()
                    ->where('email', $identity['email'])
                    ->lockForUpdate()
                    ->first();

                if ($existingUser !== null) {
                    return null;
                }

                [$firstName, $lastName] = $this->nameParts(
                    $identity['name'],
                    $identity['email'],
                );

                $user = User::query()->create([
                    'name' => trim($firstName.' '.$lastName),
                    'first_name' => $firstName,
                    'last_name' => $lastName,
                    'email' => $identity['email'],
                    'password' => null,
                    'status' => 'active',
                ]);

                $user->forceFill([
                    'email_verified_at' => now(),
                ])->save();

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

            if (
                User::query()
                    ->where('email', $identity['email'])
                    ->exists()
            ) {
                return null;
            }

            throw $exception;
        }
    }

    /**
     * Explicitly link a verified Google identity to a user.
     *
     * @param array{sub: string, email: string, email_verified: true, name: string} $identity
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

                // This Google identity is already linked to another user.
                if ($socialAccount !== null) {
                    return (int) $socialAccount->user_id === (int) $user->getKey();
                }

                // A user cannot link a second Google identity.
                $existingGoogleAccount = $user->socialAccounts()
                    ->where('provider', 'google')
                    ->lockForUpdate()
                    ->exists();

                if ($existingGoogleAccount) {
                    return false;
                }

                $user->socialAccounts()->create([
                    'provider' => 'google',
                    'provider_user_id' => $identity['sub'],
                    'email' => $identity['email'],
                ]);

                // Only mark the email verified when the Google identity
                // belongs to the same email address as the user.
                if (
                    $user->email === $identity['email']
                    && ! $user->hasVerifiedEmail()
                ) {
                    $user->forceFill([
                        'email_verified_at' => now(),
                    ])->save();
                }

                return true;
            }, attempts: 3);
        } catch (UniqueConstraintViolationException) {
            // A concurrent request may have linked this identity.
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

        $firstName = mb_substr(
            $parts[0] ?? Str::before($email, '@'),
            0,
            255,
        );

        $lastName = mb_substr(
            $parts[1] ?? '',
            0,
            255,
        );

        return [$firstName, $lastName];
    }
}