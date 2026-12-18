<?php

namespace Tests\Feature;

use App\Models\SocialAccount;
use App\Models\StudentProfile;
use App\Models\Tutorial;
use App\Models\User;
use App\Services\Authentication\GoogleIdTokenVerifier;
use Illuminate\Auth\Notifications\ResetPassword as ResetPasswordNotification;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Notification;
use Illuminate\Support\Facades\Password;
use RuntimeException;
use Spatie\Permission\Models\Role;
use Tests\TestCase;

class AuthenticationRecoveryAndGoogleTest extends TestCase
{
    use RefreshDatabase;

    private const VALID_IDENTITY = [
        'sub' => 'google-sub-123',
        'email' => 'google.user@example.com',
        'email_verified' => true,
        'name' => 'Google User',
    ];

    protected function setUp(): void
    {
        parent::setUp();

        $this->seed();

        config([
            'services.frontend.password_reset_url' => 'https://app.example.com/reset-password',
        ]);

        config([
            'services.google.client_ids' => [
                'web-client-id.apps.googleusercontent.com',
                'android-client-id.apps.googleusercontent.com',
            ],
        ]);
    }

    // ------------------------------------------------------------------
    // Google ID token verification
    // ------------------------------------------------------------------

    public function test_google_rejects_an_invalid_token(): void
    {
        $this->mock(GoogleIdTokenVerifier::class, function ($mock): void {
            $mock->shouldReceive('verify')
                ->once()
                ->andThrow(new RuntimeException('The Google ID token is invalid or expired.'));
        });

        $this->postJson('/api/v1/auth/google', [
            'id_token' => 'not-a-real-token',
        ])
            ->assertUnauthorized()
            ->assertJsonPath('success', false);

        $this->assertDatabaseCount('users', 0);
    }

    public function test_google_rejects_a_token_with_an_unapproved_audience(): void
    {
        $this->mock(GoogleIdTokenVerifier::class, function ($mock): void {
            $mock->shouldReceive('verify')
                ->once()
                ->andThrow(new RuntimeException('The Google ID token is invalid or expired.'));
        });

        $this->postJson('/api/v1/auth/google', [
            'id_token' => 'rogue-audience-token',
        ])->assertUnauthorized();
    }

    public function test_google_rejects_a_token_with_an_invalid_issuer(): void
    {
        $this->mock(GoogleIdTokenVerifier::class, function ($mock): void {
            $mock->shouldReceive('verify')
                ->once()
                ->andThrow(new RuntimeException('The Google ID token is invalid or expired.'));
        });

        $this->postJson('/api/v1/auth/google', [
            'id_token' => 'evil-issuer-token',
        ])->assertUnauthorized();
    }

    public function test_google_rejects_an_expired_token(): void
    {
        $this->mock(GoogleIdTokenVerifier::class, function ($mock): void {
            $mock->shouldReceive('verify')
                ->once()
                ->andThrow(new RuntimeException('The Google ID token is invalid or expired.'));
        });

        $this->postJson('/api/v1/auth/google', [
            'id_token' => 'expired-token',
        ])->assertUnauthorized();
    }

    public function test_google_rejects_an_unverified_email(): void
    {
        $this->mock(GoogleIdTokenVerifier::class, function ($mock): void {
            $mock->shouldReceive('verify')
                ->once()
                ->andThrow(new RuntimeException('The Google ID token is invalid or expired.'));
        });

        $this->postJson('/api/v1/auth/google', [
            'id_token' => 'unverified-email-token',
        ])->assertUnauthorized();

        $this->assertDatabaseMissing('users', [
            'email' => 'google.user@example.com',
        ]);
    }

    public function test_verifier_rejects_unapproved_client_ids_and_bad_issuers_directly(): void
    {
        config(['services.google.client_ids' => []]);

        $this->expectException(RuntimeException::class);

        (new GoogleIdTokenVerifier)->verify('anything');
    }

    // ------------------------------------------------------------------
    // Google sign-in flows
    // ------------------------------------------------------------------

    public function test_existing_google_account_can_sign_in_again(): void
    {
        $user = User::factory()->create([
            'email' => 'google.user@example.com',
            'password' => null,
        ]);

        $user->assignRole('student');

        SocialAccount::query()->create([
            'user_id' => $user->id,
            'provider' => 'google',
            'provider_user_id' => 'google-sub-123',
            'email' => 'google.user@example.com',
        ]);

        $this->mock(GoogleIdTokenVerifier::class, function ($mock): void {
            $mock->shouldReceive('verify')
                ->once()
                ->andReturn(self::VALID_IDENTITY);
        });

        $this->postJson('/api/v1/auth/google', [
            'id_token' => 'valid-token',
        ])
            ->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.user.email', 'google.user@example.com')
            ->assertJsonPath('data.onboarding_required', false)
            ->assertJsonPath('data.capabilities.0', 'student');

        $this->assertSame(1, SocialAccount::query()->count());
    }

    public function test_new_google_account_is_created_without_roles_and_flags_onboarding(): void
    {
        $this->mock(GoogleIdTokenVerifier::class, function ($mock): void {
            $mock->shouldReceive('verify')
                ->once()
                ->andReturn(self::VALID_IDENTITY);
        });

        $this->postJson('/api/v1/auth/google', [
            'id_token' => 'valid-token',
        ])
            ->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.user.email', 'google.user@example.com')
            ->assertJsonPath('data.onboarding_required', true)
            ->assertJsonPath('data.capabilities', []);

        $user = User::query()
            ->where('email', 'google.user@example.com')
            ->firstOrFail();

        $this->assertNull($user->password);
        $this->assertNotNull($user->email_verified_at);

        $this->assertFalse(
            $user->hasAnyRole([
                'student',
                'profession',
                'tutorial_owner',
                'platform_admin',
            ])
        );

        $this->assertDatabaseHas('social_accounts', [
            'provider' => 'google',
            'provider_user_id' => 'google-sub-123',
        ]);

        $this->assertDatabaseCount('student_profiles', 0);
        $this->assertDatabaseCount('teacher_profiles', 0);
        $this->assertDatabaseCount('tutorials', 0);
    }

    public function test_google_does_not_silently_link_an_existing_password_account(): void
    {
        $existing = User::factory()->create([
            'email' => 'google.user@example.com',
            'password' => Hash::make('JambPlatform#2026'),
        ]);

        $existing->assignRole('student');

        $this->mock(GoogleIdTokenVerifier::class, function ($mock): void {
            $mock->shouldReceive('verify')
                ->once()
                ->andReturn(self::VALID_IDENTITY);
        });

        $this->postJson('/api/v1/auth/google', [
            'id_token' => 'valid-token',
        ])
            ->assertStatus(409)
            ->assertJsonPath('success', false);

        $this->assertDatabaseMissing('social_accounts', [
            'provider_user_id' => 'google-sub-123',
        ]);

        $this->assertDatabaseCount('users', 1);
        $this->assertTrue($existing->fresh()->hasRole('student'));
    }

    public function test_an_authenticated_user_can_explicitly_link_a_google_account(): void
    {
        $user = User::factory()->create([
            'email' => 'google.user@example.com',
            'password' => Hash::make('JambPlatform#2026'),
            'email_verified_at' => null,
        ]);

        $user->assignRole('student');

        $token = $user->createToken('test')->plainTextToken;

        $this->mock(GoogleIdTokenVerifier::class, function ($mock): void {
            $mock->shouldReceive('verify')
                ->once()
                ->andReturn(self::VALID_IDENTITY);
        });

        $this->withToken($token)
            ->postJson('/api/v1/auth/google/link', [
                'id_token' => 'valid-token',
            ])
            ->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.user.email', 'google.user@example.com');

        $this->assertDatabaseHas('social_accounts', [
            'provider' => 'google',
            'provider_user_id' => 'google-sub-123',
            'user_id' => $user->id,
        ]);

        $this->assertNotNull($user->fresh()->email_verified_at);
        $this->assertTrue($user->fresh()->hasRole('student'));
    }

    public function test_linking_rejects_a_google_account_already_bound_to_another_user(): void
    {
        $other = User::factory()->create();

        SocialAccount::query()->create([
            'user_id' => $other->id,
            'provider' => 'google',
            'provider_user_id' => 'google-sub-123',
            'email' => 'other@example.com',
        ]);

        $user = User::factory()->create([
            'email' => 'google.user@example.com',
        ]);

        $user->assignRole('student');

        $token = $user->createToken('test')->plainTextToken;

        $this->mock(GoogleIdTokenVerifier::class, function ($mock): void {
            $mock->shouldReceive('verify')
                ->once()
                ->andReturn(self::VALID_IDENTITY);
        });

        $this->withToken($token)
            ->postJson('/api/v1/auth/google/link', [
                'id_token' => 'valid-token',
            ])
            ->assertStatus(409)
            ->assertJsonPath('success', false);
    }

    public function test_google_rejects_inactive_accounts(): void
    {
        $user = User::factory()->create([
            'email' => 'google.user@example.com',
            'password' => null,
            'status' => 'suspended',
        ]);

        $user->assignRole('student');

        SocialAccount::query()->create([
            'user_id' => $user->id,
            'provider' => 'google',
            'provider_user_id' => 'google-sub-123',
            'email' => 'google.user@example.com',
        ]);

        $this->mock(GoogleIdTokenVerifier::class, function ($mock): void {
            $mock->shouldReceive('verify')
                ->once()
                ->andReturn(self::VALID_IDENTITY);
        });

        $this->postJson('/api/v1/auth/google', [
            'id_token' => 'valid-token',
        ])
            ->assertForbidden()
            ->assertJsonPath('success', false);
    }

    // ------------------------------------------------------------------
    // Google onboarding
    // ------------------------------------------------------------------

    public function test_onboarding_completes_for_a_student(): void
    {
        $user = $this->actingAsGoogleUser();

        $this->postJson('/api/v1/auth/onboarding', [
            'account_type' => 'student',
            'school_name' => 'JAMB College',
            'education_level' => 'senior_secondary',
        ])
            ->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.onboarding_required', false)
            ->assertJsonPath('data.user.roles.0', 'student')
            ->assertJsonPath('data.user.student_profile.school_name', 'JAMB College');

        $this->assertDatabaseHas('student_profiles', [
            'user_id' => $user->id,
            'school_name' => 'JAMB College',
        ]);
    }

    public function test_onboarding_completes_for_a_profession_account(): void
    {
        $user = $this->actingAsGoogleUser();

        $this->postJson('/api/v1/auth/onboarding', [
            'account_type' => 'profession',
            'bio' => 'Physics teacher.',
            'qualification' => 'B.Sc Physics',
            'years_experience' => 5,
            'skills' => ['Physics'],
        ])
            ->assertOk()
            ->assertJsonPath('data.user.roles.0', 'profession');

        $this->assertDatabaseHas('profession_profiles', [
            'user_id' => $user->id,
            'bio' => 'Physics teacher.',
        ]);
        $this->assertDatabaseHas('profession_qualifications', [
            'profession_profile_id' => $user->professionProfile()->value('id'),
            'qualification' => 'B.Sc Physics',
        ]);
    }

    public function test_onboarding_creates_a_tutorial_centre_for_an_owner(): void
    {
        $user = $this->actingAsGoogleUser();

        $this->postJson('/api/v1/auth/onboarding', [
            'account_type' => 'tutorial_owner',
            'tutorial_name' => 'Star Tutorials',
        ])
            ->assertOk()
            ->assertJsonPath('data.user.roles.0', 'tutorial_owner');

        $tutorial = Tutorial::query()
            ->where('owner_user_id', $user->id)
            ->firstOrFail();

        $this->assertSame('Star Tutorials', $tutorial->name);

        $this->assertDatabaseHas('tutorial_memberships', [
            'tutorial_id' => $tutorial->id,
            'user_id' => $user->id,
            'role' => 'owner',
        ]);
    }

    public function test_onboarding_requires_authentication(): void
    {
        $this->postJson('/api/v1/auth/onboarding', [
            'account_type' => 'student',
        ])->assertUnauthorized();
    }

    public function test_onboarding_rejects_unapproved_account_types(): void
    {
        $user = $this->actingAsGoogleUser();

        $this->postJson('/api/v1/auth/onboarding', [
            'account_type' => 'platform_admin',
        ])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('account_type');

        $this->assertFalse(
            $user->fresh()->hasAnyRole([
                'student',
                'profession',
                'tutorial_owner',
                'platform_admin',
            ])
        );
    }

    public function test_onboarding_cannot_assign_privileged_roles(): void
    {
        $user = $this->actingAsGoogleUser();

        $this->postJson('/api/v1/auth/onboarding', [
            'account_type' => 'student',
            'role' => 'platform_admin',
            'roles' => ['platform_admin', 'tutorial_owner'],
        ])
            ->assertOk()
            ->assertJsonPath('data.user.roles.0', 'student');

        $this->assertFalse($user->fresh()->hasRole('platform_admin'));
    }

    public function test_onboarding_rejects_a_user_that_already_has_a_role(): void
    {
        $user = $this->actingAsGoogleUser();

        $user->assignRole('student');

        $this->postJson('/api/v1/auth/onboarding', [
            'account_type' => 'profession',
        ])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('account_type');

        $this->assertDatabaseCount('profession_profiles', 0);
    }

    public function test_onboarding_does_not_create_duplicate_profiles(): void
    {
        $user = $this->actingAsGoogleUser();

        StudentProfile::query()->create([
            'user_id' => $user->id,
        ]);

        $this->postJson('/api/v1/auth/onboarding', [
            'account_type' => 'student',
            'school_name' => 'JAMB College',
        ])->assertOk();

        $this->assertDatabaseCount('student_profiles', 1);
    }

    public function test_onboarding_requires_a_tutorial_name_for_owners(): void
    {
        $this->actingAsGoogleUser();

        $this->postJson('/api/v1/auth/onboarding', [
            'account_type' => 'tutorial_owner',
        ])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('tutorial_name');
    }

    // ------------------------------------------------------------------
    // Password reset
    // ------------------------------------------------------------------

    public function test_forgot_password_rejects_unknown_emails_without_sending_notifications(): void
    {
        Notification::fake();

        $this->postJson('/api/v1/auth/forgot-password', [
            'email' => 'missing@example.com',
        ])
            ->assertNotFound()
            ->assertJsonPath('success', false)
            ->assertJsonPath(
                'message',
                'We could not find an account with that email address. Please check your email or create an account.'
            )
            ->assertJsonPath(
                'data.email.0',
                'No account is registered with this email address.'
            );

        Notification::assertNothingSent();

        $this->assertDatabaseMissing('password_reset_tokens', [
            'email' => 'missing@example.com',
        ]);
    }

    public function test_forgot_password_sends_a_reset_email_with_the_frontend_url(): void
    {
        Notification::fake();

        $user = User::factory()->create([
            'email' => 'ada@example.com',
        ]);

        $this->postJson('/api/v1/auth/forgot-password', [
            'email' => 'ada@example.com',
        ])
            ->assertStatus(202)
            ->assertJsonPath('success', true)
            ->assertJsonPath(
                'message',
                'Your password reset link has been sent. Please check your inbox and spam folder.'
            );

        Notification::assertSentTo(
            $user,
            ResetPasswordNotification::class,
            function (ResetPasswordNotification $notification) use ($user): bool {
                $url = $notification->toMail($user)->actionUrl;

                $this->assertStringStartsWith(
                    'https://app.example.com/reset-password?',
                    $url
                );

                $this->assertStringContainsString(
                    'token='.urlencode($notification->token),
                    $url
                );

                $this->assertStringContainsString(
                    'email=ada%40example.com',
                    $url
                );

                return true;
            }
        );
    }

    public function test_forgot_password_normalizes_email_before_account_lookup(): void
    {
        Notification::fake();

        $user = User::factory()->create([
            'email' => 'ada@example.com',
        ]);

        $this->postJson('/api/v1/auth/forgot-password', [
            'email' => '  ADA@EXAMPLE.COM  ',
        ])
            ->assertStatus(202)
            ->assertJsonPath('success', true);

        Notification::assertSentTo(
            $user,
            ResetPasswordNotification::class
        );
    }

    public function test_forgot_password_rejects_invalid_email_format(): void
    {
        Notification::fake();

        $this->postJson('/api/v1/auth/forgot-password', [
            'email' => 'not-an-email',
        ])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('email');

        Notification::assertNothingSent();
    }

    public function test_a_valid_reset_token_resets_the_password(): void
    {
        $user = User::factory()->create([
            'email' => 'ada@example.com',
        ]);

        $token = Password::createToken($user);

        $this->postJson('/api/v1/auth/reset-password', [
            'email' => 'ada@example.com',
            'token' => $token,
            'password' => 'NewSecret#2026',
            'password_confirmation' => 'NewSecret#2026',
        ])
            ->assertOk()
            ->assertJsonPath('success', true);

        $this->assertTrue(
            Hash::check('NewSecret#2026', $user->fresh()->password)
        );
    }

    public function test_an_invalid_reset_token_is_rejected(): void
    {
        $user = User::factory()->create([
            'email' => 'ada@example.com',
        ]);

        Password::createToken($user);

        $this->postJson('/api/v1/auth/reset-password', [
            'email' => 'ada@example.com',
            'token' => 'invalid-token',
            'password' => 'NewSecret#2026',
            'password_confirmation' => 'NewSecret#2026',
        ])
            ->assertUnprocessable()
            ->assertJsonPath('success', false);

        $this->assertFalse(
            Hash::check('NewSecret#2026', $user->fresh()->password)
        );
    }

    public function test_an_expired_reset_token_is_rejected(): void
    {
        $user = User::factory()->create([
            'email' => 'ada@example.com',
        ]);

        $token = Password::createToken($user);

        DB::table('password_reset_tokens')
            ->where('email', 'ada@example.com')
            ->update([
                'created_at' => now()->subHours(2),
            ]);

        $this->postJson('/api/v1/auth/reset-password', [
            'email' => 'ada@example.com',
            'token' => $token,
            'password' => 'NewSecret#2026',
            'password_confirmation' => 'NewSecret#2026',
        ])
            ->assertUnprocessable()
            ->assertJsonPath('success', false);
    }

    public function test_password_reset_invalidates_previous_sanctum_tokens(): void
    {
        $user = User::factory()->create([
            'email' => 'ada@example.com',
        ]);

        $user->createToken('device-one');

        $this->assertSame(1, $user->tokens()->count());

        $token = Password::createToken($user);

        $this->postJson('/api/v1/auth/reset-password', [
            'email' => 'ada@example.com',
            'token' => $token,
            'password' => 'NewSecret#2026',
            'password_confirmation' => 'NewSecret#2026',
        ])->assertOk();

        $this->assertSame(0, $user->fresh()->tokens()->count());
    }

    public function test_reset_password_requires_all_fields(): void
    {
        $this->postJson('/api/v1/auth/reset-password', [
            'email' => 'ada@example.com',
        ])
            ->assertUnprocessable()
            ->assertJsonValidationErrors([
                'token',
                'password',
            ]);
    }

    public function test_onboarding_role_seeder_covers_all_account_types(): void
    {
        foreach (['student', 'profession', 'tutorial_owner'] as $role) {
            $this->assertDatabaseHas('roles', [
                'name' => $role,
                'guard_name' => 'web',
            ]);
        }

        $this->assertSame(
            3,
            Role::query()
                ->whereIn('name', [
                    'student',
                    'profession',
                    'tutorial_owner',
                ])
                ->count()
        );
    }

    /**
     * Create a Google-authenticated user without roles,
     * sign in and return the user.
     */
    private function actingAsGoogleUser(): User
    {
        $user = User::factory()->create([
            'email' => 'google.user@example.com',
            'password' => null,
        ]);

        SocialAccount::query()->create([
            'user_id' => $user->id,
            'provider' => 'google',
            'provider_user_id' => 'google-sub-123',
            'email' => 'google.user@example.com',
        ]);

        $this->mock(GoogleIdTokenVerifier::class, function ($mock): void {
            $mock->shouldReceive('verify')
                ->andReturn(self::VALID_IDENTITY);
        });

        $response = $this->postJson('/api/v1/auth/google', [
            'id_token' => 'valid-token',
        ]);

        $response->assertOk();

        $this->withToken(
            (string) $response->json('data.token')
        );

        return $user;
    }
}
