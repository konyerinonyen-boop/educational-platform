<?php

namespace App\Repositories\Eloquent;

use App\Models\JobApplication;
use App\Models\JobVacancy;
use App\Models\Profession;
use App\Models\ProfessionProfile;
use App\Models\Tutorial;
use App\Models\TutorialEmployment;
use App\Repositories\Contracts\RecruitmentRepositoryInterface;
use Illuminate\Contracts\Pagination\LengthAwarePaginator;
use Illuminate\Database\Eloquent\Collection;

class EloquentRecruitmentRepository implements RecruitmentRepositoryInterface
{
    public function professions(bool $activeOnly = true): Collection
    {
        return Profession::query()
            ->when($activeOnly, fn ($query) => $query->where('is_active', true))
            ->orderBy('category')
            ->orderBy('name')
            ->get();
    }

    public function createProfession(array $attributes): Profession
    {
        return Profession::query()->create($attributes);
    }

    public function professionProfile(int $userId): ?ProfessionProfile
    {
        return ProfessionProfile::query()
            ->with(['primaryProfession', 'professions', 'qualifications', 'workExperiences'])
            ->where('user_id', $userId)
            ->first();
    }

    public function saveProfessionProfile(ProfessionProfile $profile, array $attributes): ProfessionProfile
    {
        $profile->fill($attributes)->save();

        if (array_key_exists('profession_ids', $attributes)) {
            $profile->professions()->sync($attributes['profession_ids'] ?? []);
        }

        return $profile->refresh()->load(['primaryProfession', 'professions', 'qualifications', 'workExperiences']);
    }

    public function paginateJobs(array $filters): LengthAwarePaginator
    {
        return JobVacancy::query()
            ->with(['tutorial:id,name,slug', 'profession:id,name,category'])
            ->where('status', 'published')
            ->where(fn ($query) => $query->whereNull('application_deadline')->orWhere('application_deadline', '>=', now()))
            ->when($filters['search'] ?? null, fn ($query, $search) => $query->where(fn ($query) => $query
                ->where('title', 'like', '%'.$search.'%')
                ->orWhere('description', 'like', '%'.$search.'%')
                ->orWhere('location', 'like', '%'.$search.'%')))
            ->when($filters['profession_id'] ?? null, fn ($query, $id) => $query->where('profession_id', $id))
            ->when($filters['employment_type'] ?? null, fn ($query, $type) => $query->where('employment_type', $type))
            ->when($filters['work_arrangement'] ?? null, fn ($query, $arrangement) => $query->where('work_arrangement', $arrangement))
            ->when($filters['location'] ?? null, fn ($query, $location) => $query->where('location', 'like', '%'.$location.'%'))
            ->latest('created_at')
            ->paginate(min(max((int) ($filters['per_page'] ?? 15), 1), 50));
    }

    public function findPublishedJob(int $id): ?JobVacancy
    {
        return JobVacancy::query()
            ->with(['tutorial:id,name,slug', 'profession:id,name,category'])
            ->where('status', 'published')
            ->find($id);
    }

    public function findJobForCentre(Tutorial $tutorial, int $id): ?JobVacancy
    {
        return JobVacancy::query()->where('tutorial_id', $tutorial->getKey())->find($id);
    }

    public function createJob(Tutorial $tutorial, array $attributes): JobVacancy
    {
        return $tutorial->jobVacancies()->create($attributes);
    }

    public function saveJob(JobVacancy $job, array $attributes): JobVacancy
    {
        $job->fill($attributes)->save();

        return $job->refresh()->load(['tutorial:id,name,slug', 'profession:id,name,category']);
    }

    public function deleteJob(JobVacancy $job): void
    {
        // JobVacancy uses SoftDeletes, so application history remains intact.
        $job->delete();
    }

    public function paginateCentreJobs(Tutorial $tutorial, array $filters): LengthAwarePaginator
    {
        return JobVacancy::query()
            ->where('tutorial_id', $tutorial->getKey())
            ->with('profession:id,name,category')
            ->withCount('applications')
            ->when($filters['status'] ?? null, fn ($query, $status) => $query->where('status', $status))
            ->latest()
            ->paginate(min(max((int) ($filters['per_page'] ?? 15), 1), 50));
    }

    public function createApplication(JobVacancy $job, int $applicantId, array $attributes): JobApplication
    {
        return $job->applications()->create(array_merge($attributes, [
            'applicant_id' => $applicantId,
            'submitted_at' => now(),
        ]));
    }

    public function findApplication(int $id, bool $lock = false): ?JobApplication
    {
        $query = JobApplication::query()->with(['vacancy.tutorial', 'applicant.professionProfile.primaryProfession', 'interviews']);
        if ($lock) {
            $query->lockForUpdate();
        }

        return $query->find($id);
    }

    public function paginateUserApplications(int $userId): LengthAwarePaginator
    {
        return JobApplication::query()
            ->with(['vacancy.tutorial:id,name,slug', 'vacancy.profession:id,name,category', 'interviews'])
            ->where('applicant_id', $userId)
            ->latest('submitted_at')
            ->paginate(20);
    }

    public function paginateJobApplications(JobVacancy $job, array $filters): LengthAwarePaginator
    {
        return $job->applications()
            ->with(['applicant.professionProfile.primaryProfession', 'applicant.professionProfile.qualifications', 'applicant.professionProfile.workExperiences', 'interviews'])
            ->when($filters['status'] ?? null, fn ($query, $status) => $query->where('status', $status))
            ->latest('submitted_at')
            ->paginate(min(max((int) ($filters['per_page'] ?? 15), 1), 50));
    }

    public function createInterview(JobApplication $application, array $attributes): void
    {
        $application->interviews()->create($attributes);
    }

    public function saveApplication(JobApplication $application, array $attributes): JobApplication
    {
        $application->fill($attributes)->save();

        return $application->refresh()->load(['vacancy.tutorial', 'applicant.professionProfile.primaryProfession', 'interviews']);
    }

    public function createEmployment(Tutorial $tutorial, JobApplication $application, array $attributes): TutorialEmployment
    {
        return $tutorial->employments()->create(array_merge($attributes, [
            'user_id' => $application->applicant_id,
            'job_application_id' => $application->getKey(),
            'started_at' => now(),
        ]));
    }

    public function paginateUserEmployments(int $userId): LengthAwarePaginator
    {
        return TutorialEmployment::query()
            ->with('tutorial:id,name,slug')
            ->where('user_id', $userId)
            ->latest()
            ->paginate(20);
    }

    public function paginateCentreEmployments(Tutorial $tutorial): LengthAwarePaginator
    {
        return TutorialEmployment::query()
            ->where('tutorial_id', $tutorial->getKey())
            ->with('user:id,name,email')
            ->latest()
            ->paginate(20);
    }

    public function findEmploymentForCentre(Tutorial $tutorial, int $id): ?TutorialEmployment
    {
        return TutorialEmployment::query()
            ->where('tutorial_id', $tutorial->getKey())
            ->with('user:id,name,email')
            ->find($id);
    }

    public function saveEmployment(TutorialEmployment $employment, array $attributes): TutorialEmployment
    {
        $employment->fill($attributes)->save();

        return $employment->refresh()->load('user:id,name,email');
    }
}
