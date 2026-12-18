<?php

namespace Tests\Feature;

use App\Models\User;
use App\Notifications\AuthOtpCodeNotification;
use App\Repositories\Contracts\UserRepositoryInterface;
use Illuminate\Auth\Events\Verified;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Event;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Notification;
use Illuminate\Support\Facades\URL;
use Spatie\Permission\Models\Role;
use Tests\TestCase;

class AuthApiTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();

        $this->seed();

        config(['services.frontend.sign_in_url' => 'https://app.example.com/sign-in']);
    }

    public function test_registration_creates_user_and_student_profile_and_sends_verification(): void
    {
        Notification::fake();

        $response = $this->postJson('/api/v1/auth/register', $this->registrationPayload());

        $response
            ->assertCreated()
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.user.name', 'Ada Lovelace')
            ->assertJsonMissingPath('data.user.password')
            ->assertJsonStructure([
                'success',
                'message',
                'data' => [
                    'user' => ['id', 'name', 'email', 'roles', 'student_profile'],
                ],
            ]);

        $user = User::query()->where('email', 'ada@example.com')->firstOrFail();

        $this->assertSame('Ada Lovelace', $user->name);
        $this->assertTrue(Hash::check('JambPlatform#2026', $user->password));
        $this->assertNull($user->email_verified_at);
        $this->assertDatabaseHas('student_profiles', ['user_id' => $user->id]);
        Notification::assertSentTo($user, AuthOtpCodeNotification::class);
    }

    public function test_registration_assigns_the_student_role_by_default(): void
    {
        $this->postJson('/api/v1/auth/register', $this->registrationPayload())
            ->assertCreated();

        $user = User::query()->where('email', 'ada@example.com')->firstOrFail();

        $this->assertTrue($user->hasRole('student'));
    }

    public function test_registration_rejects_duplicate_email(): void
    {
        User::factory()->create(['email' => 'ada@example.com']);

        $this->postJson('/api/v1/auth/register', $this->registrationPayload())
            ->assertUnprocessable()
            ->assertJsonValidationErrors('email');
    }

    public function test_registration_rejects_duplicate_phone(): void
    {
        User::factory()->create(['phone' => '08012345678']);

        $this->postJson('/api/v1/auth/register', $this->registrationPayload([
            'phone' => '08012345678',
        ]))
            ->assertUnprocessable()
            ->assertJsonValidationErrors('phone');
    }

    public function test_registration_rolls_back_if_student_role_assignment_fails(): void
    {
        Role::query()
            ->where('name', 'student')
            ->where('guard_name', 'web')
            ->delete();

        $this->postJson('/api/v1/auth/register', $this->registrationPayload())
            ->assertServerError();

        $this->assertDatabaseMissing('users', ['email' => 'ada@example.com']);
        $this->assertDatabaseCount('student_profiles', 0);
    }

    public function test_registration_rolls_back_if_student_profile_creation_fails(): void
    {
        $repository = \Mockery::mock(UserRepositoryInterface::class);
        $repository->shouldReceive('create')
            ->once()
            ->andReturnUsing(fn (array $attributes): User => User::query()->create($attributes));
        $repository->shouldReceive('createStudentProfile')
            ->once()
            ->andThrow(new \RuntimeException('Profile creation failed.'));
        $this->app->instance(UserRepositoryInterface::class, $repository);

        $this->postJson('/api/v1/auth/register', $this->registrationPayload())
            ->assertServerError();

        $this->assertDatabaseMissing('users', ['email' => 'ada@example.com']);
        $this->assertDatabaseCount('student_profiles', 0);
    }

    public function test_registration_cannot_assign_a_privileged_role(): void
    {
        $this->postJson('/api/v1/auth/register', $this->registrationPayload([
            'role' => 'platform_admin',
            'roles' => ['platform_admin', 'tutorial_owner', 'tutorial_staff'],
            'email_verified_at' => now()->toISOString(),
            'phone_verified_at' => now()->toISOString(),
        ]))->assertCreated();

        $user = User::query()->where('email', 'ada@example.com')->firstOrFail();

        $this->assertTrue($user->hasRole('student'));
        $this->assertFalse($user->hasAnyRole(['platform_admin', 'tutorial_owner', 'tutorial_staff']));
        $this->assertNull($user->email_verified_at);
        $this->assertNull($user->phone_verified_at);
    }

    public function test_login_returns_a_sanctum_token_for_valid_credentials(): void
    {
        User::factory()->create([
            'email' => 'ada@example.com',
            'password' => Hash::make('JambPlatform#2026'),
        ]);

        $this->postJson('/api/v1/auth/login', [
            'email' => 'ada@example.com',
            'password' => 'JambPlatform#2026',
        ])
            ->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonStructure([
                'success',
                'message',
                'data' => ['user' => ['id', 'roles'], 'token'],
            ])
            ->assertJsonMissingPath('data.user.password');

        $this->assertDatabaseCount('personal_access_tokens', 1);
    }

    public function test_login_rejects_an_incorrect_password(): void
    {
        User::factory()->create([
            'email' => 'ada@example.com',
            'password' => Hash::make('JambPlatform#2026'),
        ]);

        $this->postJson('/api/v1/auth/login', [
            'email' => 'ada@example.com',
            'password' => 'incorrect-password',
        ])
            ->assertUnauthorized()
            ->assertJsonPath('success', false);

        $this->assertDatabaseCount('personal_access_tokens', 0);
    }

    public function test_login_rejects_unknown_email_without_issuing_tokens(): void
    {
        $this->postJson('/api/v1/auth/login', [
            'email' => 'missing@example.com',
            'password' => 'JambPlatform#2026',
        ])
            ->assertUnauthorized()
            ->assertJsonPath('success', false);

        $this->assertDatabaseCount('personal_access_tokens', 0);
    }

    public function test_login_rejects_inactive_accounts_without_issuing_tokens(): void
    {
        User::factory()->create([
            'email' => 'ada@example.com',
            'password' => Hash::make('JambPlatform#2026'),
            'status' => 'suspended',
        ]);

        $this->postJson('/api/v1/auth/login', [
            'email' => 'ada@example.com',
            'password' => 'JambPlatform#2026',
        ])
            ->assertForbidden()
            ->assertJsonPath('success', false);

        $this->assertDatabaseCount('personal_access_tokens', 0);
    }

    public function test_logout_revokes_only_the_current_access_token(): void
    {
        $user = User::factory()->create();
        $currentToken = $user->createToken('current');
        $otherToken = $user->createToken('other');

        $this->withToken($currentToken->plainTextToken)
            ->postJson('/api/v1/auth/logout')
            ->assertOk()
            ->assertJsonPath('success', true);

        $this->assertDatabaseMissing('personal_access_tokens', [
            'id' => $currentToken->accessToken->id,
        ]);
        $this->assertDatabaseHas('personal_access_tokens', [
            'id' => $otherToken->accessToken->id,
        ]);
    }

    public function test_me_requires_authentication(): void
    {
        $this->getJson('/api/v1/auth/me')->assertUnauthorized();
    }

    public function test_authenticated_me_returns_roles_and_profile_information(): void
    {
        $user = User::factory()->create();
        $user->assignRole('student');
        $user->studentProfile()->create(['school_name' => 'JAMB College']);
        $token = $user->createToken('test')->plainTextToken;

        $this->withToken($token)
            ->getJson('/api/v1/auth/me')
            ->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.user.roles.0', 'student')
            ->assertJsonPath('data.user.student_profile.school_name', 'JAMB College')
            ->assertJsonMissingPath('data.user.student_profile.user_id')
            ->assertJsonMissingPath('data.user.student_profile.created_at')
            ->assertJsonMissingPath('data.user.password');
    }

    public function test_authenticated_me_uses_allowlisted_teacher_profile_fields(): void
    {
        $user = User::factory()->create();
        $user->teacherProfile()->create([
            'bio' => 'Experienced mathematics teacher.',
            'qualification' => 'B.Ed Mathematics',
            'years_experience' => 8,
            'subjects' => ['Mathematics', 'Physics'],
            'is_verified' => true,
        ]);
        $token = $user->createToken('test')->plainTextToken;

        $this->withToken($token)
            ->getJson('/api/v1/auth/me')
            ->assertOk()
            ->assertJsonPath('data.user.teacher_profile.bio', 'Experienced mathematics teacher.')
            ->assertJsonPath('data.user.teacher_profile.subjects.0', 'Mathematics')
            ->assertJsonPath('data.user.teacher_profile.is_verified', true)
            ->assertJsonMissingPath('data.user.teacher_profile.user_id')
            ->assertJsonMissingPath('data.user.teacher_profile.created_at');
    }

    public function test_me_includes_linked_identity_providers_without_exposing_provider_ids(): void
    {
        $user = User::factory()->create();
        $user->socialAccounts()->create([
            'provider' => 'google',
            'provider_user_id' => 'private-provider-id',
            'email' => $user->email,
        ]);
        $token = $user->createToken('test')->plainTextToken;

        $this->withToken($token)
            ->getJson('/api/v1/auth/me')
            ->assertOk()
            ->assertJsonPath('data.user.linked_providers.0', 'google')
            ->assertJsonMissing(['provider_user_id' => 'private-provider-id']);
    }

    public function test_unverified_users_can_retrieve_auth_status_but_cannot_accept_invitations(): void
    {
        Notification::fake();
        $user = User::factory()->unverified()->create();
        $token = $user->createToken('test')->plainTextToken;

        $this->withToken($token)
            ->getJson('/api/v1/auth/me')
            ->assertOk();

        $this->withToken($token)
            ->postJson('/api/v1/invitations/some-token/accept')
            ->assertForbidden();

        $this->withToken($token)
            ->getJson('/api/user')
            ->assertForbidden();

        $this->withToken($token)
            ->postJson('/api/v1/auth/email/verification-notification')
            ->assertAccepted();
    }

    public function test_suspended_users_cannot_use_protected_invitation_routes(): void
    {
        $user = User::factory()->create(['status' => 'suspended']);
        $token = $user->createToken('test')->plainTextToken;

        $this->withToken($token)
            ->postJson('/api/v1/invitations/some-token/accept')
            ->assertForbidden()
            ->assertJsonPath('message', 'This account is not active.');
    }

    public function test_signed_verification_link_marks_email_verified(): void
    {
        Event::fake([Verified::class]);

        $user = User::factory()->unverified()->create();
        $url = URL::temporarySignedRoute('verification.verify', now()->addMinutes(30), [
            'id' => $user->id,
            'hash' => sha1($user->getEmailForVerification()),
        ]);

        $this->getJson($url)
            ->assertOk()
            ->assertSee('Email verified')
            ->assertSee('Continue to sign in');

        // Replaying the link still validates but reports an already-verified result.
        $this->getJson($url)
            ->assertOk()
            ->assertSee('already verified');

        $this->assertNotNull($user->fresh()->email_verified_at);
        Event::assertDispatchedTimes(Verified::class, 1);
    }

    public function test_verification_rejects_a_tampered_signed_link(): void
    {
        $user = User::factory()->unverified()->create();
        $emailHash = sha1($user->getEmailForVerification());
        $url = URL::temporarySignedRoute('verification.verify', now()->addMinutes(30), [
            'id' => $user->id,
            'hash' => $emailHash,
        ]);
        $tamperedUrl = str_replace($emailHash, str_repeat('0', 40), $url);

        $this->getJson($tamperedUrl)->assertForbidden();

        $this->assertNull($user->fresh()->email_verified_at);
    }

    public function test_verification_notification_requires_authentication_and_sends_notification(): void
    {
        Notification::fake();
        $user = User::factory()->unverified()->create();
        $token = $user->createToken('test')->plainTextToken;

        $this->withToken($token)
            ->postJson('/api/v1/auth/email/verification-notification')
            ->assertAccepted()
            ->assertJsonPath('success', true);

        Notification::assertSentTo($user, AuthOtpCodeNotification::class);
    }

    /**
     * @param  array<string, mixed>  $overrides
     * @return array<string, mixed>
     */
    private function registrationPayload(array $overrides = []): array
    {
        return array_merge([
            'first_name' => 'Ada',
            'last_name' => 'Lovelace',
            'email' => 'ada@example.com',
            'phone' => '08012345678',
            'password' => 'JambPlatform#2026',
            'password_confirmation' => 'JambPlatform#2026',
        ], $overrides);
    }
}
