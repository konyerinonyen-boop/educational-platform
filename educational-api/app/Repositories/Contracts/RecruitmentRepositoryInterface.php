<?php

namespace App\Repositories\Contracts;

use App\Models\JobApplication;
use App\Models\JobVacancy;
use App\Models\Profession;
use App\Models\ProfessionProfile;
use App\Models\Tutorial;
use App\Models\TutorialEmployment;
use Illuminate\Contracts\Pagination\LengthAwarePaginator;
use Illuminate\Database\Eloquent\Collection;

interface RecruitmentRepositoryInterface
{
    /** @return Collection<int, Profession> */
    public function professions(bool $activeOnly = true): Collection;

    public function createProfession(array $attributes): Profession;

    public function professionProfile(int $userId): ?ProfessionProfile;

    public function saveProfessionProfile(ProfessionProfile $profile, array $attributes): ProfessionProfile;

    public function paginateJobs(array $filters): LengthAwarePaginator;

    public function findPublishedJob(int $id): ?JobVacancy;

    public function findJobForCentre(Tutorial $tutorial, int $id): ?JobVacancy;

    public function createJob(Tutorial $tutorial, array $attributes): JobVacancy;

    public function saveJob(JobVacancy $job, array $attributes): JobVacancy;

    public function deleteJob(JobVacancy $job): void;

    public function paginateCentreJobs(Tutorial $tutorial, array $filters): LengthAwarePaginator;

    public function createApplication(JobVacancy $job, int $applicantId, array $attributes): JobApplication;

    public function findApplication(int $id, bool $lock = false): ?JobApplication;

    public function paginateUserApplications(int $userId): LengthAwarePaginator;

    public function paginateJobApplications(JobVacancy $job, array $filters): LengthAwarePaginator;

    public function createInterview(JobApplication $application, array $attributes): void;

    public function saveApplication(JobApplication $application, array $attributes): JobApplication;

    public function createEmployment(Tutorial $tutorial, JobApplication $application, array $attributes): TutorialEmployment;

    public function paginateUserEmployments(int $userId): LengthAwarePaginator;

    public function paginateCentreEmployments(Tutorial $tutorial): LengthAwarePaginator;

    public function findEmploymentForCentre(Tutorial $tutorial, int $id): ?TutorialEmployment;

    public function saveEmployment(TutorialEmployment $employment, array $attributes): TutorialEmployment;
}
