<?php

namespace Tests\Feature;

use App\Models\Tutorial;
use App\Models\TutorialMembership;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;
use Spatie\Permission\Models\Role;
use Tests\TestCase;

class TutorialCentreApiTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();

        $this->seed();

    }

    /*
    |--------------------------------------------------------------------------
    | Centre Creation
    |--------------------------------------------------------------------------
    */

    public function test_tutorial_owner_can_create_a_tutorial_centre(): void
    {
        $owner = $this->createUserWithRole('tutorial_owner');

        Sanctum::actingAs($owner);

        $this->postJson('/api/v1/tutorials', [
            'name' => 'Bright Future Academy',
            'description' => 'A tutorial centre for JAMB candidates.',
            'address' => 'Benin City, Edo State',
            'joining_policy' => 'approval',
        ])
            ->assertCreated()
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.tutorial.name', 'Bright Future Academy')
            ->assertJsonPath('data.tutorial.joining_policy', 'approval')
            ->assertJsonPath('data.tutorial.members_count', 1);

        $tutorial = Tutorial::query()
            ->where('name', 'Bright Future Academy')
            ->firstOrFail();

        $this->assertSame($owner->id, $tutorial->owner_user_id);

        $this->assertDatabaseHas('tutorial_memberships', [
            'tutorial_id' => $tutorial->id,
            'user_id' => $owner->id,
            'role' => 'owner',
            'status' => 'active',
        ]);
    }

    public function test_student_cannot_create_a_tutorial_centre(): void
    {
        $student = $this->createUserWithRole('student');

        Sanctum::actingAs($student);

        $this->postJson('/api/v1/tutorials', [
            'name' => 'Unauthorised Academy',
        ])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('account');

        $this->assertDatabaseMissing('tutorials', [
            'name' => 'Unauthorised Academy',
        ]);
    }

    public function test_tutorial_centre_creation_requires_a_name(): void
    {
        $owner = $this->createUserWithRole('tutorial_owner');

        Sanctum::actingAs($owner);

        $this->postJson('/api/v1/tutorials', [
            'description' => 'No centre name provided.',
        ])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('name');
    }

    public function test_invalid_joining_policy_is_rejected(): void
    {
        $owner = $this->createUserWithRole('tutorial_owner');

        Sanctum::actingAs($owner);

        $this->postJson('/api/v1/tutorials', [
            'name' => 'Test Academy',
            'joining_policy' => 'unrestricted',
        ])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('joining_policy');
    }


    /*
    |--------------------------------------------------------------------------
    | Centre Discovery
    |--------------------------------------------------------------------------
    */

    public function test_authenticated_users_can_browse_active_tutorial_centres(): void
    {
        $student = $this->createUserWithRole('student');

        $activeTutorial = $this->createTutorial(
            $this->createUserWithRole('tutorial_owner'),
            ['name' => 'Active Academy']
        );

        $this->createTutorial(
            $this->createUserWithRole('tutorial_owner'),
            [
                'name' => 'Inactive Academy',
                'status' => 'inactive',
            ]
        );

        Sanctum::actingAs($student);

        $this->getJson('/api/v1/tutorials')
            ->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonFragment([
                'name' => 'Active Academy',
            ])
            ->assertJsonMissing([
                'name' => 'Inactive Academy',
            ]);
    }

    public function test_unauthenticated_users_cannot_browse_tutorial_centres(): void
    {
        $this->getJson('/api/v1/tutorials')
            ->assertUnauthorized();
    }

    public function test_user_can_view_an_active_tutorial_centre(): void
    {
        $student = $this->createUserWithRole('student');

        $tutorial = $this->createTutorial(
            $this->createUserWithRole('tutorial_owner')
        );

        Sanctum::actingAs($student);

        $this->getJson('/api/v1/tutorials/'.$tutorial->id)
            ->assertOk()
            ->assertJsonPath('data.tutorial.id', $tutorial->id)
            ->assertJsonPath('data.tutorial.name', $tutorial->name);
    }


    /*
    |--------------------------------------------------------------------------
    | Student Joining
    |--------------------------------------------------------------------------
    */

    public function test_student_joining_requires_owner_approval_when_policy_is_approval(): void
    {
        $student = $this->createUserWithRole('student');

        $tutorial = $this->createTutorial(
            $this->createUserWithRole('tutorial_owner'),
            ['joining_policy' => 'approval']
        );

        Sanctum::actingAs($student);

        $this->postJson('/api/v1/tutorials/'.$tutorial->id.'/join')
            ->assertAccepted()
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.status', 'pending');

        $this->assertDatabaseHas('tutorial_memberships', [
            'tutorial_id' => $tutorial->id,
            'user_id' => $student->id,
            'role' => 'student',
            'status' => 'pending',
        ]);
    }

    public function test_student_automatically_joins_when_policy_is_automatic(): void
    {
        $student = $this->createUserWithRole('student');

        $tutorial = $this->createTutorial(
            $this->createUserWithRole('tutorial_owner'),
            ['joining_policy' => 'automatic']
        );

        Sanctum::actingAs($student);

        $this->postJson('/api/v1/tutorials/'.$tutorial->id.'/join')
            ->assertOk()
            ->assertJsonPath('data.status', 'active');

        $this->assertDatabaseHas('tutorial_memberships', [
            'tutorial_id' => $tutorial->id,
            'user_id' => $student->id,
            'status' => 'active',
        ]);
    }

    public function test_teacher_cannot_join_as_a_student(): void
    {
        $teacher = $this->createUserWithRole('teacher');

        $tutorial = $this->createTutorial(
            $this->createUserWithRole('tutorial_owner')
        );

        Sanctum::actingAs($teacher);

        $this->postJson('/api/v1/tutorials/'.$tutorial->id.'/join')
            ->assertUnprocessable()
            ->assertJsonValidationErrors('account');
    }

    public function test_student_cannot_submit_the_same_pending_request_twice(): void
    {
        $student = $this->createUserWithRole('student');

        $tutorial = $this->createTutorial(
            $this->createUserWithRole('tutorial_owner'),
            ['joining_policy' => 'approval']
        );

        Sanctum::actingAs($student);

        $this->postJson('/api/v1/tutorials/'.$tutorial->id.'/join')
            ->assertAccepted();

        $this->postJson('/api/v1/tutorials/'.$tutorial->id.'/join')
            ->assertUnprocessable()
            ->assertJsonValidationErrors('membership');

        $this->assertDatabaseCount('tutorial_memberships', 2);
    }


    /*
    |--------------------------------------------------------------------------
    | Membership Management
    |--------------------------------------------------------------------------
    */

    public function test_tutorial_owner_can_view_membership_requests(): void
    {
        $owner = $this->createUserWithRole('tutorial_owner');

        $tutorial = $this->createTutorial($owner);

        $student = $this->createUserWithRole('student');

        $this->createMembership($tutorial, $student, [
            'role' => 'student',
            'status' => 'pending',
        ]);

        Sanctum::actingAs($owner);

        $this->getJson('/api/v1/tutorials/'.$tutorial->id.'/memberships')
            ->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonFragment([
                'id' => $student->id,
                'email' => $student->email,
            ])
            ->assertJsonStructure([
                'data' => [
                    'memberships' => [
                        ['id', 'tutorial_id', 'role', 'status', 'joined_at'],
                    ],
                    'pagination',
                ],
            ]);
    }

    public function test_membership_listing_is_paginated(): void
    {
        $owner = $this->createUserWithRole('tutorial_owner');
        $tutorial = $this->createTutorial($owner);

        foreach (range(1, 25) as $i) {
            $this->createMembership(
                $tutorial,
                $this->createUserWithRole('student'),
                ['role' => 'student', 'status' => 'active']
            );
        }

        Sanctum::actingAs($owner);

        $response = $this->getJson('/api/v1/tutorials/'.$tutorial->id.'/memberships');

        $response->assertOk();

        $this->assertSame(20, count($response->json('data.memberships')));
        $this->assertSame(1, $response->json('data.pagination.current_page'));
        $this->assertSame(2, $response->json('data.pagination.last_page'));
        $this->assertSame(26, $response->json('data.pagination.total'));

        foreach ($response->json('data.memberships') as $membership) {
            $this->assertSame($tutorial->id, $membership['tutorial_id']);
        }
    }

    public function test_tutorial_owner_can_approve_a_student_request(): void
    {
        $owner = $this->createUserWithRole('tutorial_owner');

        $tutorial = $this->createTutorial($owner);

        $student = $this->createUserWithRole('student');

        $membership = $this->createMembership($tutorial, $student, [
            'role' => 'student',
            'status' => 'pending',
        ]);

        Sanctum::actingAs($owner);

        $this->patchJson(
            '/api/v1/tutorials/'.$tutorial->id.'/memberships/'.$membership->id,
            ['status' => 'active']
        )
            ->assertOk()
            ->assertJsonPath('data.status', 'active');

        $this->assertDatabaseHas('tutorial_memberships', [
            'id' => $membership->id,
            'status' => 'active',
        ]);
    }

    public function test_tutorial_owner_can_reject_a_student_request(): void
    {
        $owner = $this->createUserWithRole('tutorial_owner');

        $tutorial = $this->createTutorial($owner);

        $student = $this->createUserWithRole('student');

        $membership = $this->createMembership($tutorial, $student, [
            'role' => 'student',
            'status' => 'pending',
        ]);

        Sanctum::actingAs($owner);

        $this->patchJson(
            '/api/v1/tutorials/'.$tutorial->id.'/memberships/'.$membership->id,
            ['status' => 'rejected']
        )
            ->assertOk()
            ->assertJsonPath('data.status', 'rejected');

        $this->assertDatabaseHas('tutorial_memberships', [
            'id' => $membership->id,
            'status' => 'rejected',
        ]);
    }

    public function test_student_cannot_approve_membership_requests(): void
    {
        $owner = $this->createUserWithRole('tutorial_owner');

        $tutorial = $this->createTutorial($owner);

        $student = $this->createUserWithRole('student');

        $membership = $this->createMembership($tutorial, $student, [
            'role' => 'student',
            'status' => 'pending',
        ]);

        $anotherStudent = $this->createUserWithRole('student');

        Sanctum::actingAs($anotherStudent);

        $this->patchJson(
            '/api/v1/tutorials/'.$tutorial->id.'/memberships/'.$membership->id,
            ['status' => 'active']
        )->assertNotFound();
    }

    public function test_owner_cannot_review_a_membership_from_another_centre(): void
    {
        $ownerOne = $this->createUserWithRole('tutorial_owner');
        $ownerTwo = $this->createUserWithRole('tutorial_owner');

        $tutorialOne = $this->createTutorial($ownerOne);
        $tutorialTwo = $this->createTutorial($ownerTwo);

        $student = $this->createUserWithRole('student');

        $membership = $this->createMembership($tutorialTwo, $student, [
            'role' => 'student',
            'status' => 'pending',
        ]);

        Sanctum::actingAs($ownerOne);

        $this->patchJson(
            '/api/v1/tutorials/'.$tutorialOne->id.'/memberships/'.$membership->id,
            ['status' => 'active']
        )->assertNotFound();
    }


    /*
    |--------------------------------------------------------------------------
    | Centre Updates
    |--------------------------------------------------------------------------
    */

    public function test_tutorial_owner_can_update_their_centre(): void
    {
        $owner = $this->createUserWithRole('tutorial_owner');

        $tutorial = $this->createTutorial($owner);

        Sanctum::actingAs($owner);

        $this->patchJson('/api/v1/tutorials/'.$tutorial->id, [
            'name' => 'Updated Academy',
            'joining_policy' => 'automatic',
        ])
            ->assertOk()
            ->assertJsonPath('data.tutorial.name', 'Updated Academy')
            ->assertJsonPath('data.tutorial.joining_policy', 'automatic');

        $this->assertDatabaseHas('tutorials', [
            'id' => $tutorial->id,
            'name' => 'Updated Academy',
            'joining_policy' => 'automatic',
        ]);
    }

    public function test_another_owner_cannot_update_someone_elses_centre(): void
    {
        $ownerOne = $this->createUserWithRole('tutorial_owner');
        $ownerTwo = $this->createUserWithRole('tutorial_owner');

        $tutorial = $this->createTutorial($ownerOne);

        Sanctum::actingAs($ownerTwo);

        $this->patchJson('/api/v1/tutorials/'.$tutorial->id, [
            'name' => 'Unauthorised Update',
        ])->assertNotFound();

        $this->assertDatabaseHas('tutorials', [
            'id' => $tutorial->id,
            'name' => $tutorial->name,
        ]);
    }


    /*
    |--------------------------------------------------------------------------
    | Test Helpers
    |--------------------------------------------------------------------------
    */

    private function createUserWithRole(string $role): User
    {
        Role::findOrCreate($role, 'web');

        $user = User::factory()->create();

        $user->assignRole($role);

        return $user;
    }

    private function createTutorial(
        User $owner,
        array $overrides = []
    ): Tutorial {
        $tutorial = Tutorial::query()->create(array_merge([
            'owner_user_id' => $owner->id,
            'name' => 'Test Tutorial Centre',
            'slug' => 'test-centre-'.Str::lower(Str::random(10)),
            'description' => 'Test tutorial centre description.',
            'status' => 'active',
            'joining_policy' => 'approval',
        ], $overrides));

        $this->createMembership($tutorial, $owner, [
            'role' => 'owner',
            'status' => 'active',
            'joined_at' => now(),
        ]);

        return $tutorial;
    }

    private function createMembership(
        Tutorial $tutorial,
        User $user,
        array $overrides = []
    ): TutorialMembership {
        return TutorialMembership::query()->create(array_merge([
            'tutorial_id' => $tutorial->id,
            'user_id' => $user->id,
            'role' => 'student',
            'status' => 'active',
            'joined_at' => now(),
        ], $overrides));
    }
}
