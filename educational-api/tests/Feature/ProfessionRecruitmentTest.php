<?php

namespace Tests\Feature;

use App\Models\JobApplication;
use App\Models\JobVacancy;
use App\Models\Profession;
use App\Models\Tutorial;
use App\Models\User;
use Database\Seeders\DatabaseSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Notification;
use Illuminate\Support\Str;
use Tests\TestCase;

class ProfessionRecruitmentTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        Notification::fake();
        $this->seed(DatabaseSeeder::class);
    }

    public function test_profession_registration_creates_a_profession_role_and_profile(): void
    {
        $profession = Profession::query()->where('slug', 'teacher')->firstOrFail();

        $response = $this->postJson('/api/v1/auth/register', [
            'first_name' => 'Ada',
            'last_name' => 'Okafor',
            'email' => 'ada.profession@example.test',
            'password' => 'correct-horse-battery',
            'password_confirmation' => 'correct-horse-battery',
            'account_type' => 'profession',
            'primary_profession_id' => $profession->getKey(),
            'headline' => 'Secondary school mathematics teacher',
            'skills' => ['Mathematics', 'Lesson planning'],
            'years_experience' => 6,
        ]);

        $response->assertCreated()
            ->assertJsonPath('data.user.roles.0', 'profession')
            ->assertJsonPath('data.user.profession_profile.primary_profession.name', 'Teacher')
            ->assertJsonPath('data.user.profession_profile.skills.0', 'Mathematics');
        $this->assertDatabaseHas('profession_profiles', [
            'user_id' => $response->json('data.user.id'),
            'primary_profession_id' => $profession->getKey(),
        ]);
    }

    public function test_legacy_teacher_registration_value_is_normalized_to_profession(): void
    {
        $response = $this->postJson('/api/v1/auth/register', [
            'first_name' => 'Musa',
            'last_name' => 'Teacher',
            'email' => 'legacy.teacher@example.test',
            'password' => 'correct-horse-battery',
            'password_confirmation' => 'correct-horse-battery',
            'account_type' => 'teacher',
        ]);

        $response->assertCreated()
            ->assertJsonPath('data.user.roles.0', 'profession')
            ->assertJsonStructure(['data' => ['user' => ['profession_profile']]]);
    }

    public function test_profession_user_can_discover_and_apply_without_student_membership(): void
    {
        $owner = $this->owner();
        $tutorial = $this->tutorial($owner);
        $job = $this->vacancy($tutorial);
        $profession = $this->professionUser();

        $this->actingAs($profession, 'sanctum')->getJson('/api/v1/jobs')
            ->assertOk()
            ->assertJsonPath('data.jobs.0.id', $job->getKey());
        $this->actingAs($profession, 'sanctum')->postJson('/api/v1/jobs/'.$job->getKey().'/applications', [
            'cover_letter' => 'I have relevant industry experience.',
        ])->assertCreated()
            ->assertJsonPath('data.application.status', 'submitted');

        $this->assertDatabaseHas('job_applications', [
            'job_vacancy_id' => $job->getKey(),
            'applicant_id' => $profession->getKey(),
            'status' => 'submitted',
        ]);
        $this->assertDatabaseMissing('tutorial_memberships', [
            'tutorial_id' => $tutorial->getKey(),
            'user_id' => $profession->getKey(),
            'role' => 'student',
        ]);
    }

    public function test_duplicate_job_applications_are_rejected(): void
    {
        $tutorial = $this->tutorial($this->owner());
        $job = $this->vacancy($tutorial);
        $profession = $this->professionUser();
        $this->apply($profession, $job);

        $this->actingAs($profession, 'sanctum')
            ->postJson('/api/v1/jobs/'.$job->getKey().'/applications', [])
            ->assertUnprocessable();
        $this->assertDatabaseCount('job_applications', 1);
    }

    public function test_only_the_centre_owner_can_review_applicants_and_hiring_creates_employment(): void
    {
        $owner = $this->owner();
        $otherOwner = $this->owner();
        $tutorial = $this->tutorial($owner);
        $job = $this->vacancy($tutorial);
        $profession = $this->professionUser();
        $application = $this->apply($profession, $job);

        $this->actingAs($otherOwner, 'sanctum')
            ->getJson('/api/v1/tutorials/'.$tutorial->getKey().'/jobs/'.$job->getKey().'/applications')
            ->assertForbidden();

        $this->actingAs($owner, 'sanctum')
            ->patchJson('/api/v1/tutorials/'.$tutorial->getKey().'/job-applications/'.$application->getKey(), [
                'action' => 'shortlist',
            ])->assertOk();
        $this->actingAs($owner, 'sanctum')
            ->patchJson('/api/v1/tutorials/'.$tutorial->getKey().'/job-applications/'.$application->getKey(), [
                'action' => 'offer',
                'offer_salary' => 250000,
            ])->assertOk();
        $this->actingAs($owner, 'sanctum')
            ->patchJson('/api/v1/tutorials/'.$tutorial->getKey().'/job-applications/'.$application->getKey(), [
                'action' => 'hire',
                'employment_role' => 'Mathematics teacher',
            ])->assertOk()
            ->assertJsonPath('data.application.status', 'hired');

        $this->assertDatabaseHas('tutorial_employments', [
            'tutorial_id' => $tutorial->getKey(),
            'user_id' => $profession->getKey(),
            'role' => 'Mathematics teacher',
            'status' => 'active',
        ]);
        $this->assertDatabaseMissing('tutorial_memberships', [
            'tutorial_id' => $tutorial->getKey(),
            'user_id' => $profession->getKey(),
            'role' => 'student',
        ]);
    }

    public function test_employment_permissions_are_scoped_to_one_tutorial_centre(): void
    {
        $owner = $this->owner();
        $tutorial = $this->tutorial($owner);
        $profession = $this->professionUser();
        $tutorial->employments()->create([
            'user_id' => $profession->getKey(),
            'role' => 'Centre manager',
            'permissions' => ['manage_recruitment'],
            'status' => 'active',
            'started_at' => now(),
        ]);
        $job = $this->vacancy($tutorial);

        $this->actingAs($profession, 'sanctum')
            ->getJson('/api/v1/tutorials/'.$tutorial->getKey().'/jobs')
            ->assertOk();

        $otherTutorial = $this->tutorial($this->owner());
        $this->actingAs($profession, 'sanctum')
            ->getJson('/api/v1/tutorials/'.$otherTutorial->getKey().'/jobs')
            ->assertForbidden();
        $this->assertDatabaseHas('job_vacancies', ['id' => $job->getKey()]);
    }

    public function test_administrators_can_add_professions_without_code_changes(): void
    {
        $admin = User::factory()->create();
        $admin->assignRole('platform_admin');

        $this->actingAs($admin, 'sanctum')->postJson('/api/v1/admin/professions', [
            'name' => 'Learning Experience Designer',
            'category' => 'Learning Design',
        ])->assertCreated()
            ->assertJsonPath('data.profession.slug', 'learning-experience-designer');

        $this->assertDatabaseHas('professions', [
            'slug' => 'learning-experience-designer',
            'category' => 'Learning Design',
        ]);
    }

    public function test_profession_user_can_withdraw_an_application(): void
    {
        $tutorial = $this->tutorial($this->owner());
        $job = $this->vacancy($tutorial);
        $profession = $this->professionUser();
        $application = $this->apply($profession, $job);

        $this->actingAs($profession, 'sanctum')
            ->deleteJson('/api/v1/me/job-applications/'.$application->getKey())
            ->assertOk()
            ->assertJsonPath('data.application.status', 'withdrawn');
    }

    private function owner(): User
    {
        $user = User::factory()->create();
        $user->assignRole('tutorial_owner');

        return $user;
    }

    private function professionUser(): User
    {
        $user = User::factory()->create();
        $user->assignRole('profession');
        $user->professionProfile()->create();

        return $user;
    }

    private function tutorial(User $owner): Tutorial
    {
        $tutorial = Tutorial::query()->create([
            'owner_user_id' => $owner->getKey(),
            'name' => fake()->company(),
            'slug' => Str::lower(Str::random(20)),
            'status' => 'active',
            'joining_policy' => 'approval',
        ]);
        $tutorial->memberships()->create([
            'user_id' => $owner->getKey(),
            'role' => 'owner',
            'status' => 'active',
            'joined_at' => now(),
        ]);

        return $tutorial;
    }

    private function vacancy(Tutorial $tutorial): JobVacancy
    {
        return $tutorial->jobVacancies()->create([
            'posted_by' => $tutorial->owner_user_id,
            'profession_id' => Profession::query()->where('slug', 'teacher')->value('id'),
            'title' => 'Mathematics Teacher',
            'description' => 'Teach senior secondary mathematics.',
            'required_qualifications' => ['B.Ed or equivalent'],
            'responsibilities' => 'Plan lessons and assess learners.',
            'experience_years' => 2,
            'employment_type' => 'full_time',
            'work_arrangement' => 'onsite',
            'location' => 'Lagos',
            'status' => 'published',
        ]);
    }

    private function apply(User $profession, JobVacancy $job): JobApplication
    {
        $this->actingAs($profession, 'sanctum')
            ->postJson('/api/v1/jobs/'.$job->getKey().'/applications', [
                'cover_letter' => 'I am applying for this position.',
            ])
            ->assertCreated();

        return $job->applications()->where('applicant_id', $profession->getKey())->firstOrFail();
    }
}
