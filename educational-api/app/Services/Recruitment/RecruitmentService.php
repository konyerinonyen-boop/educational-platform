<?php

namespace App\Services\Recruitment;

use App\Models\JobApplication;
use App\Models\JobVacancy;
use App\Models\ProfessionProfile;
use App\Models\Tutorial;
use App\Models\TutorialEmployment;
use App\Models\User;
use App\Repositories\Contracts\RecruitmentRepositoryInterface;
use Illuminate\Auth\Access\AuthorizationException;
use Illuminate\Contracts\Pagination\LengthAwarePaginator;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

class RecruitmentService
{
    public function __construct(private readonly RecruitmentRepositoryInterface $recruitment) {}

    /** @return Collection<int, \App\Models\Profession> */
    public function professions(bool $activeOnly = true): Collection
    {
        return $this->recruitment->professions($activeOnly);
    }

    /** @param array{name: string, category: string, is_active?: bool} $attributes */
    public function createProfession(User $actor, array $attributes): \App\Models\Profession
    {
        if (! $actor->hasAnyRole(['platform_admin', 'super_admin'])) {
            throw new AuthorizationException('Only platform administrators can add professions.');
        }

        $slug = Str::slug($attributes['name']);
        if ($this->recruitment->professions(false)->contains('slug', $slug)) {
            throw ValidationException::withMessages(['name' => 'A profession with this name already exists.']);
        }

        return $this->recruitment->createProfession([
            'name' => trim($attributes['name']),
            'slug' => $slug,
            'category' => trim($attributes['category']),
            'is_active' => $attributes['is_active'] ?? true,
        ]);
    }

    public function professionProfile(User $user): ProfessionProfile
    {
        $this->assertProfessionAccount($user);

        return $this->recruitment->professionProfile($user->getKey())
            ?? $user->professionProfile()->create();
    }

    public function professionCvPath(User $user): string
    {
        $this->assertProfessionAccount($user);
        $path = $user->professionProfile?->cv_path;
        if ($path === null) {
            throw new \Illuminate\Database\Eloquent\ModelNotFoundException();
        }

        return $path;
    }

    public function applicationCvPath(User $actor, int $applicationId): string
    {
        $application = $this->recruitment->findApplication($applicationId);
        if ($application === null || $application->cv_path === null) {
            throw new \Illuminate\Database\Eloquent\ModelNotFoundException();
        }

        if ((int) $application->applicant_id !== (int) $actor->getKey()) {
            $this->assertCanManageRecruitment($actor, $application->vacancy->tutorial);
        }

        return $application->cv_path;
    }

    /** @param array<string, mixed> $attributes */
    public function updateProfessionProfile(User $user, array $attributes): ProfessionProfile
    {
        $this->assertProfessionAccount($user);
        $profile = $user->professionProfile()->firstOrCreate();
        $profileAttributes = array_diff_key($attributes, array_flip(['qualifications', 'work_experiences', 'cv', 'profile_photo']));

        return DB::transaction(function () use ($profile, $attributes, $profileAttributes): ProfessionProfile {
            if (array_key_exists('qualifications', $attributes)) {
                $profile->qualifications()->delete();
                foreach ($attributes['qualifications'] ?? [] as $qualification) {
                    $profile->qualifications()->create($qualification);
                }
            }

            if (array_key_exists('work_experiences', $attributes)) {
                $profile->workExperiences()->delete();
                foreach ($attributes['work_experiences'] ?? [] as $experience) {
                    $profile->workExperiences()->create($experience);
                }
            }

            return $this->recruitment->saveProfessionProfile($profile, $profileAttributes);
        });
    }

    /** @param array<string, mixed> $filters */
    public function jobs(array $filters): LengthAwarePaginator
    {
        return $this->recruitment->paginateJobs($filters);
    }

    public function publishedJob(int $id): JobVacancy
    {
        return $this->recruitment->findPublishedJob($id) ?? throw new \Illuminate\Database\Eloquent\ModelNotFoundException();
    }

    /** @param array<string, mixed> $attributes */
    public function createJob(User $actor, Tutorial $tutorial, array $attributes): JobVacancy
    {
        $this->assertCanManageRecruitment($actor, $tutorial);
        $attributes['posted_by'] = $actor->getKey();
        $attributes['currency'] = strtoupper($attributes['currency'] ?? 'NGN');

        return $this->recruitment->createJob($tutorial, $attributes);
    }

    /** @param array<string, mixed> $attributes */
    public function updateJob(User $actor, Tutorial $tutorial, int $jobId, array $attributes): JobVacancy
    {
        $this->assertCanManageRecruitment($actor, $tutorial);
        $job = $this->recruitment->findJobForCentre($tutorial, $jobId);
        if ($job === null) {
            throw new \Illuminate\Database\Eloquent\ModelNotFoundException();
        }

        if ($job->status === 'closed' && ($attributes['status'] ?? null) !== 'published') {
            throw ValidationException::withMessages(['status' => 'Closed vacancies cannot be edited or reopened.']);
        }
        if (isset($attributes['currency'])) {
            $attributes['currency'] = strtoupper($attributes['currency']);
        }

        return $this->recruitment->saveJob($job, $attributes);
    }

    public function deleteJob(User $actor, Tutorial $tutorial, int $jobId): void
    {
        $this->assertCanManageRecruitment($actor, $tutorial);

        $job = $this->recruitment->findJobForCentre($tutorial, $jobId);
        if ($job === null) {
            throw new \Illuminate\Database\Eloquent\ModelNotFoundException();
        }

        $this->recruitment->deleteJob($job);
    }

    /** @param array<string, mixed> $filters */
    public function centreJobs(User $actor, Tutorial $tutorial, array $filters): LengthAwarePaginator
    {
        $this->assertCanManageRecruitment($actor, $tutorial);

        return $this->recruitment->paginateCentreJobs($tutorial, $filters);
    }

    /** @param array<string, mixed> $attributes */
    public function apply(User $applicant, int $jobId, array $attributes): JobApplication
    {
        $this->assertProfessionAccount($applicant);
        $profile = $applicant->professionProfile;
        if ($profile === null) {
            throw ValidationException::withMessages(['profile' => 'Complete your Profession profile before applying.']);
        }

        return DB::transaction(function () use ($applicant, $jobId, $attributes, $profile): JobApplication {
            $job = JobVacancy::query()->whereKey($jobId)->lockForUpdate()->firstOrFail();
            if ($job->status !== 'published' || ($job->application_deadline !== null && $job->application_deadline->isPast())) {
                throw ValidationException::withMessages(['job' => 'This vacancy is no longer accepting applications.']);
            }
            if ($job->posted_by === $applicant->getKey()) {
                throw new AuthorizationException('You cannot apply to a vacancy posted by your account.');
            }

            $existing = $job->applications()->where('applicant_id', $applicant->getKey())->first();
            if ($existing !== null) {
                throw ValidationException::withMessages(['application' => 'You have already applied for this vacancy.']);
            }

            $cvPath = isset($attributes['cv'])
                ? $attributes['cv']->store('profession-cvs')
                : $profile->cv_path;

            return $this->recruitment->createApplication($job, $applicant->getKey(), [
                'cv_path' => $cvPath,
                'cover_letter' => $attributes['cover_letter'] ?? null,
                'status' => 'submitted',
            ])->load(['vacancy.tutorial', 'vacancy.profession']);
        });
    }

    public function withdraw(User $applicant, int $applicationId): JobApplication
    {
        $this->assertProfessionAccount($applicant);

        return DB::transaction(function () use ($applicant, $applicationId): JobApplication {
            $application = $this->recruitment->findApplication($applicationId, true);
            if ($application === null || (int) $application->applicant_id !== (int) $applicant->getKey()) {
                throw new \Illuminate\Database\Eloquent\ModelNotFoundException();
            }
            if (in_array($application->status, ['rejected', 'withdrawn', 'hired'], true)) {
                throw ValidationException::withMessages(['application' => 'This application can no longer be withdrawn.']);
            }

            return $this->recruitment->saveApplication($application, [
                'status' => 'withdrawn',
                'withdrawn_at' => now(),
            ]);
        });
    }

    /** @param array<string, mixed> $filters */
    public function myApplications(User $applicant): LengthAwarePaginator
    {
        $this->assertProfessionAccount($applicant);

        return $this->recruitment->paginateUserApplications($applicant->getKey());
    }

    /** @param array<string, mixed> $filters */
    public function jobApplications(User $actor, Tutorial $tutorial, int $jobId, array $filters): LengthAwarePaginator
    {
        $this->assertCanManageRecruitment($actor, $tutorial);
        $job = $this->recruitment->findJobForCentre($tutorial, $jobId);
        if ($job === null) {
            throw new \Illuminate\Database\Eloquent\ModelNotFoundException();
        }

        return $this->recruitment->paginateJobApplications($job, $filters);
    }

    /** @param array<string, mixed> $attributes */
    public function actOnApplication(User $actor, Tutorial $tutorial, int $applicationId, array $attributes): JobApplication
    {
        $this->assertCanManageRecruitment($actor, $tutorial);

        return DB::transaction(function () use ($actor, $tutorial, $applicationId, $attributes): JobApplication {
            $application = $this->recruitment->findApplication($applicationId, true);
            if ($application === null || (int) $application->vacancy->tutorial_id !== (int) $tutorial->getKey()) {
                throw new \Illuminate\Database\Eloquent\ModelNotFoundException();
            }

            $action = $attributes['action'];
            $newStatus = match ($action) {
                'shortlist' => 'shortlisted',
                'reject' => 'rejected',
                'interview' => 'interview_scheduled',
                'offer' => 'offered',
                'hire' => 'hired',
            };
            $allowed = match ($action) {
                'shortlist', 'reject' => in_array($application->status, ['submitted', 'shortlisted', 'interview_scheduled'], true),
                'interview' => in_array($application->status, ['submitted', 'shortlisted', 'interview_scheduled'], true),
                'offer' => in_array($application->status, ['shortlisted', 'interview_scheduled'], true),
                'hire' => $application->status === 'offered'
                    && ($application->offer_expires_at === null || $application->offer_expires_at->isFuture()),
            };
            if (! $allowed) {
                throw ValidationException::withMessages(['action' => 'This action is not available for the application status.']);
            }

            if ($action === 'interview') {
                $this->recruitment->createInterview($application, [
                    'scheduled_by' => $actor->getKey(),
                    'scheduled_at' => $attributes['scheduled_at'],
                    'mode' => $attributes['interview_mode'],
                    'location' => $attributes['location'] ?? null,
                    'notes' => $attributes['interview_notes'] ?? null,
                    'status' => 'scheduled',
                ]);
            }

            $changes = [
                'status' => $newStatus,
                'reviewed_by' => $actor->getKey(),
                'review_notes' => $attributes['review_notes'] ?? $application->review_notes,
            ];
            if ($action === 'offer') {
                $changes['offer_salary'] = $attributes['offer_salary'];
                $changes['offer_expires_at'] = $attributes['offer_expires_at'] ?? null;
            }
            if ($action === 'hire') {
                $this->recruitment->createEmployment($tutorial, $application, [
                    'role' => $attributes['employment_role'] ?: $application->vacancy->title,
                    'permissions' => [],
                    'status' => 'active',
                ]);
                $changes['hired_at'] = now();
            }

            return $this->recruitment->saveApplication($application, $changes);
        });
    }

    public function myEmployments(User $user): LengthAwarePaginator
    {
        return $this->recruitment->paginateUserEmployments($user->getKey());
    }

    public function centreEmployments(User $actor, Tutorial $tutorial): LengthAwarePaginator
    {
        $this->assertCanManageRecruitment($actor, $tutorial);

        return $this->recruitment->paginateCentreEmployments($tutorial);
    }

    /** @param array<string, mixed> $attributes */
    public function updateEmployment(User $actor, Tutorial $tutorial, int $employmentId, array $attributes): TutorialEmployment
    {
        $this->assertCanManageRecruitment($actor, $tutorial);
        $employment = $this->recruitment->findEmploymentForCentre($tutorial, $employmentId);
        if ($employment === null) {
            throw new \Illuminate\Database\Eloquent\ModelNotFoundException();
        }
        if (($attributes['status'] ?? null) === 'ended' && $employment->status !== 'ended') {
            $attributes['ended_at'] = now();
        }

        return $this->recruitment->saveEmployment($employment, $attributes);
    }

    private function assertProfessionAccount(User $user): void
    {
        if (! $user->hasRole('profession')) {
            throw new AuthorizationException('A Profession account is required for this action.');
        }
    }

    private function assertCanManageRecruitment(User $actor, Tutorial $tutorial): void
    {
        $isOwner = (int) $tutorial->owner_user_id === (int) $actor->getKey()
            && $actor->hasRole('tutorial_owner');
        $hasScopedPermission = TutorialEmployment::query()
            ->where('tutorial_id', $tutorial->getKey())
            ->where('user_id', $actor->getKey())
            ->where('status', 'active')
            ->whereJsonContains('permissions', 'manage_recruitment')
            ->exists();
        $isAdministrator = $actor->hasAnyRole(['platform_admin', 'super_admin'])
            && $actor->can('manage recruitment');

        if (! $isOwner && ! $hasScopedPermission && ! $isAdministrator) {
            throw new AuthorizationException('You are not authorized to manage recruitment for this tutorial centre.');
        }
    }
}
