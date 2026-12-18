<?php

namespace App\Services\Authentication;

use App\Exceptions\Authentication\InactiveAccountException;
use App\Exceptions\Authentication\InvalidCredentialsException;
use App\Exceptions\Authentication\InvalidVerificationLinkException;
use App\Models\Tutorial;
use App\Models\TutorialInvitation;
use App\Models\TutorialMembership;
use App\Models\User;
use App\Repositories\Contracts\UserRepositoryInterface;
use Illuminate\Auth\Events\Verified;
use Illuminate\Auth\Events\PasswordReset;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Password;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;
use Laravel\Sanctum\NewAccessToken;
use LogicException;

class AuthenticationService
{
    public function __construct(private readonly UserRepositoryInterface $users) {}

    /**
     * @param  array<string, mixed>  $attributes
     */
    public function register(array $attributes): User
    {
        $role = (string) ($attributes['account_type'] ?? 'student');

        if (! in_array($role, ['student', 'profession', 'tutorial_owner'], true)) {
            throw ValidationException::withMessages([
                'account_type' => 'Choose student, profession or tutorial owner.',
            ]);
        }

        $user = DB::transaction(fn (): User => $this->createAccount($attributes, $role));

        $this->sendVerificationNotification($user);

        return $this->getAuthenticatedUser($user);
    }

    /**
     * Create a new account using a tutorial invitation's role.
     *
     * @param  array<string, mixed>  $attributes
     */
    public function registerFromInvitation(array $attributes, TutorialInvitation $invitation): User
    {
        $user = DB::transaction(fn (): User => $this->createAccount(
            $attributes,
            $invitation->role,
            $invitation->tutorial_id,
            $invitation->invited_by,
        ));

        DB::afterCommit(fn () => $this->sendVerificationNotification($user));

        return $this->getAuthenticatedUser($user);
    }

    /**
     * @param  array<string, mixed>  $attributes
     */
    private function createAccount(
        array $attributes,
        string $accountRole,
        ?int $tutorialId = null,
        ?int $invitedBy = null,
    ): User {
        $firstName = (string) $attributes['first_name'];
        $lastName = (string) $attributes['last_name'];

        $user = $this->users->create([
            'name' => trim($firstName.' '.$lastName),
            'first_name' => $firstName,
            'last_name' => $lastName,
            'email' => (string) $attributes['email'],
            'phone' => $attributes['phone'] ?? null,
            'password' => Hash::make((string) $attributes['password']),
        ]);

        $globalRole = $this->globalRoleFor($accountRole);
        $user->assignRole($globalRole);

        if ($accountRole === 'student') {
            $profile = $this->users->createStudentProfile($user);
            $profile->fill([
                'date_of_birth' => $attributes['date_of_birth'] ?? null,
                'school_name' => $attributes['school_name'] ?? null,
                'education_level' => $attributes['education_level'] ?? null,
            ])->save();
        }

        if (in_array($accountRole, ['profession', 'teacher'], true)) {
            $user->professionProfile()->create([
                'primary_profession_id' => $attributes['primary_profession_id'] ?? null,
                'headline' => $attributes['headline'] ?? null,
                'bio' => $attributes['bio'] ?? null,
                'years_experience' => $attributes['years_experience'] ?? null,
                'skills' => $attributes['skills'] ?? $attributes['subjects'] ?? null,
                'employment_type' => $attributes['employment_type'] ?? null,
                'preferred_location' => $attributes['preferred_location'] ?? null,
                'availability' => $attributes['availability'] ?? 'available',
                'is_job_seeking' => $attributes['is_job_seeking'] ?? true,
                'portfolio_url' => $attributes['portfolio_url'] ?? null,
                'linkedin_url' => $attributes['linkedin_url'] ?? null,
            ]);

            if (! empty($attributes['qualification'])) {
                $user->professionProfile->qualifications()->create([
                    'qualification' => $attributes['qualification'],
                ]);
            }
        }

        if ($accountRole === 'tutorial_owner') {
            $tutorialName = trim((string) ($attributes['tutorial_name'] ?? ''));

            if ($tutorialName === '') {
                throw ValidationException::withMessages([
                    'tutorial_name' => 'Enter the name of your tutorial centre.',
                ]);
            }

            $tutorial = Tutorial::query()->create([
                'owner_user_id' => $user->getKey(),
                'name' => $tutorialName,
                'slug' => Str::slug($tutorialName).'-'.Str::lower(Str::random(6)),
                'contact_email' => $user->email,
                'contact_phone' => $user->phone,
                'status' => 'active',
            ]);

            $tutorial->memberships()->create([
                'user_id' => $user->getKey(),
                'role' => 'owner',
                'status' => 'active',
                'joined_at' => now(),
            ]);
        }

        if ($tutorialId !== null) {
            TutorialMembership::query()->create([
                'tutorial_id' => $tutorialId,
                'user_id' => $user->getKey(),
                'role' => $accountRole,
                'status' => 'active',
                'invited_by' => $invitedBy,
                'joined_at' => now(),
            ]);
        }

        return $this->users->findWithAuthenticationRelations($user->getKey())
            ?? throw new LogicException('The newly registered user could not be reloaded.');
    }

    private function globalRoleFor(string $accountRole): string
    {
        return match ($accountRole) {
            'student' => 'student',
            'teacher', 'profession' => 'profession',
            'tutorial_owner' => 'tutorial_owner',
            'staff' => 'tutorial_staff',
            default => throw ValidationException::withMessages([
                'account_type' => 'The selected account type is not supported.',
            ]),
        };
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

    /**
     * @param  array<string, mixed>  $attributes
     */
    public function completeOnboarding(User $authenticatedUser, array $attributes): User
    {
        $user = DB::transaction(function () use ($attributes, $authenticatedUser): User {
            $user = User::query()->lockForUpdate()->findOrFail($authenticatedUser->getKey());

            if ($user->status !== 'active') {
                throw new InactiveAccountException('This account is not active.');
            }

            if ($user->roles()->exists()) {
                throw ValidationException::withMessages([
                    'account_type' => 'Onboarding has already been completed for this account.',
                ]);
            }

            $accountType = (string) $attributes['account_type'];

            if ($accountType === 'student') {
                $user->studentProfile()->firstOrCreate([], [
                    'date_of_birth' => $attributes['date_of_birth'] ?? null,
                    'school_name' => $attributes['school_name'] ?? null,
                    'education_level' => $attributes['education_level'] ?? null,
                ]);
            }

            if ($accountType === 'profession') {
                $profile = $user->professionProfile()->firstOrCreate([], [
                    'primary_profession_id' => $attributes['primary_profession_id'] ?? null,
                    'headline' => $attributes['headline'] ?? null,
                    'bio' => $attributes['bio'] ?? null,
                    'years_experience' => $attributes['years_experience'] ?? null,
                    'skills' => $attributes['skills'] ?? $attributes['subjects'] ?? null,
                    'employment_type' => $attributes['employment_type'] ?? null,
                    'preferred_location' => $attributes['preferred_location'] ?? null,
                    'availability' => $attributes['availability'] ?? 'available',
                    'is_job_seeking' => $attributes['is_job_seeking'] ?? true,
                    'portfolio_url' => $attributes['portfolio_url'] ?? null,
                    'linkedin_url' => $attributes['linkedin_url'] ?? null,
                ]);

                if (! empty($attributes['qualification'])) {
                    $profile->qualifications()->firstOrCreate([
                        'qualification' => $attributes['qualification'],
                    ]);
                }
            }

            if ($accountType === 'tutorial_owner') {
                $tutorialName = trim((string) ($attributes['tutorial_name'] ?? ''));

                if ($tutorialName === '') {
                    throw ValidationException::withMessages([
                        'tutorial_name' => 'Enter the name of your tutorial centre.',
                    ]);
                }

                if ($user->ownedTutorials()->exists()) {
                    throw ValidationException::withMessages([
                        'account_type' => 'This account already owns a tutorial centre.',
                    ]);
                }

                $tutorial = Tutorial::query()->create([
                    'owner_user_id' => $user->getKey(),
                    'name' => $tutorialName,
                    'slug' => Str::slug($tutorialName).'-'.Str::lower(Str::random(6)),
                    'contact_email' => $user->email,
                    'contact_phone' => $user->phone,
                    'status' => 'active',
                ]);

                $tutorial->memberships()->firstOrCreate([
                    'user_id' => $user->getKey(),
                ], [
                    'role' => 'owner',
                    'status' => 'active',
                    'joined_at' => now(),
                ]);
            }

            $user->assignRole($this->globalRoleFor($accountType));

            return $user;
        });

        return $this->getAuthenticatedUser($user);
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


    /**
     * Check whether the account exists before requesting a password reset.
     *
     * @return string Laravel password broker status.
     */
    public function sendPasswordResetLink(string $email): string
    {
        $user = $this->users->findByEmail($email);

        if ($user === null) {
            return Password::INVALID_USER;
        }

        return (string) Password::sendResetLink([
            'email' => $user->email,
        ]);
    }


    /**
     * Reset a password through Laravel's Password broker and revoke all
     * existing tokens so stolen sessions cannot survive the reset.
     *
     * @param  array<string, mixed>  $credentials
     */
    public function resetPassword(array $credentials): string
    {
        $status = Password::reset($credentials, function (User $user, string $password): void {
            $user->forceFill(['password' => Hash::make($password), 'remember_token' => Str::random(60)])->save();
            $user->tokens()->delete();
            event(new PasswordReset($user));
        });

        return (string) $status;
    }

    /**
     * Report whether a verification link has already been used. Used by the
     * idempotent verification result endpoint.
     */
    public function emailAlreadyVerified(int $id, string $hash): bool
    {
        $user = $this->users->findById($id);

        return $user !== null && $user->hasVerifiedEmail() && hash_equals(sha1($user->getEmailForVerification()), $hash);
    }
}
