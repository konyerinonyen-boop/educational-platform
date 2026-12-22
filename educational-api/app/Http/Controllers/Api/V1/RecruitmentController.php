<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\ApplyForJobRequest;
use App\Http\Requests\Api\V1\CreateProfessionRequest;
use App\Http\Requests\Api\V1\JobApplicationActionRequest;
use App\Http\Requests\Api\V1\ProfessionProfileUpdateRequest;
use App\Http\Requests\Api\V1\StoreJobVacancyRequest;
use App\Http\Requests\Api\V1\UpdateTutorialEmploymentRequest;
use App\Http\Resources\Api\V1\JobApplicationResource;
use App\Http\Resources\Api\V1\JobVacancyResource;
use App\Http\Resources\Api\V1\ProfessionProfileResource;
use App\Models\Tutorial;
use App\Services\Recruitment\RecruitmentService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Storage;
use Symfony\Component\HttpFoundation\StreamedResponse;

class RecruitmentController extends Controller
{
    public function __construct(private readonly RecruitmentService $recruitment) {}

    public function professions(): JsonResponse
    {
        return $this->response('Professions retrieved successfully.', [
            'professions' => $this->recruitment->professions()->map(fn ($profession) => [
                'id' => $profession->id,
                'name' => $profession->name,
                'slug' => $profession->slug,
                'category' => $profession->category,
            ])->values(),
        ]);
    }

    public function storeProfession(CreateProfessionRequest $request): JsonResponse
    {
        $profession = $this->recruitment->createProfession($request->user(), $request->validated());

        return $this->response('Profession created successfully.', ['profession' => $profession], 201);
    }

    public function professionProfile(Request $request): JsonResponse
    {
        $profile = $this->recruitment->professionProfile($request->user());
        $profile->loadMissing(['primaryProfession', 'professions', 'qualifications', 'workExperiences']);

        return $this->response('Profession profile retrieved successfully.', [
            'profile' => ProfessionProfileResource::make($profile)->resolve($request),
        ]);
    }

    public function updateProfessionProfile(ProfessionProfileUpdateRequest $request): JsonResponse
    {
        $attributes = $request->validated();
        $profile = $this->recruitment->professionProfile($request->user());

        if ($request->hasFile('cv')) {
            $attributes['cv_path'] = $request->file('cv')->store('profession-cvs');
        }
        if ($request->hasFile('profile_photo')) {
            $attributes['profile_photo_path'] = $request->file('profile_photo')->storePublicly('profession-profile-photos', 'public');
        }

        $profile = $this->recruitment->updateProfessionProfile($request->user(), $attributes);

        return $this->response('Profession profile updated successfully.', [
            'profile' => ProfessionProfileResource::make($profile)->resolve($request),
        ]);
    }

    public function professionCv(Request $request): StreamedResponse
    {
        return Storage::disk('local')->download($this->recruitment->professionCvPath($request->user()));
    }

    public function jobs(Request $request): JsonResponse
    {
        $page = $this->recruitment->jobs($request->only([
            'search',
            'profession_id',
            'employment_type',
            'work_arrangement',
            'location',
            'per_page',
        ]));

        return $this->response('Published vacancies retrieved successfully.', [
            'jobs' => JobVacancyResource::collection($page->getCollection())->resolve($request),
            'pagination' => $this->pagination($page),
        ]);
    }

    public function showJob(Request $request, int $job): JsonResponse
    {
        return $this->response('Vacancy retrieved successfully.', [
            'job' => JobVacancyResource::make($this->recruitment->publishedJob($job))->resolve($request),
        ]);
    }

    public function apply(ApplyForJobRequest $request, int $job): JsonResponse
    {
        $application = $this->recruitment->apply($request->user(), $job, $request->validated());

        return $this->response('Job application submitted successfully.', [
            'application' => JobApplicationResource::make($application)->resolve($request),
        ], 201);
    }

    public function myApplications(Request $request): JsonResponse
    {
        $page = $this->recruitment->myApplications($request->user());

        return $this->response('Your applications retrieved successfully.', [
            'applications' => JobApplicationResource::collection($page->getCollection())->resolve($request),
            'pagination' => $this->pagination($page),
        ]);
    }

    public function withdraw(Request $request, int $application): JsonResponse
    {
        $application = $this->recruitment->withdraw($request->user(), $application);

        return $this->response('Job application withdrawn successfully.', [
            'application' => JobApplicationResource::make($application)->resolve($request),
        ]);
    }

    public function applicationCv(Request $request, int $application): StreamedResponse
    {
        $path = $this->recruitment->applicationCvPath($request->user(), $application);

        return Storage::disk('local')->download($path);
    }

    public function storeJob(StoreJobVacancyRequest $request, Tutorial $tutorial): JsonResponse
    {
        $job = $this->recruitment->createJob($request->user(), $tutorial, $request->validated());

        return $this->response('Vacancy created successfully.', [
            'job' => JobVacancyResource::make($job->load(['tutorial', 'profession']))->resolve($request),
        ], 201);
    }

    public function updateJob(StoreJobVacancyRequest $request, Tutorial $tutorial, int $job): JsonResponse
    {
        $vacancy = $this->recruitment->updateJob($request->user(), $tutorial, $job, $request->validated());

        return $this->response('Vacancy updated successfully.', [
            'job' => JobVacancyResource::make($vacancy)->resolve($request),
        ]);
    }

    public function destroyJob(Request $request, Tutorial $tutorial, int $job): JsonResponse
    {
        $this->recruitment->deleteJob($request->user(), $tutorial, $job);

        return $this->response('Vacancy deleted successfully. Applications and recruitment history have been retained.', []);
    }

    public function centreJobs(Request $request, Tutorial $tutorial): JsonResponse
    {
        $page = $this->recruitment->centreJobs($request->user(), $tutorial, $request->only(['status', 'per_page']));

        return $this->response('Centre vacancies retrieved successfully.', [
            'jobs' => JobVacancyResource::collection($page->getCollection())->resolve($request),
            'pagination' => $this->pagination($page),
        ]);
    }

    public function applications(Request $request, Tutorial $tutorial, int $job): JsonResponse
    {
        $page = $this->recruitment->jobApplications($request->user(), $tutorial, $job, $request->only(['status', 'per_page']));

        return $this->response('Vacancy applications retrieved successfully.', [
            'applications' => JobApplicationResource::collection($page->getCollection())->resolve($request),
            'pagination' => $this->pagination($page),
        ]);
    }

    public function actOnApplication(JobApplicationActionRequest $request, Tutorial $tutorial, int $application): JsonResponse
    {
        $result = $this->recruitment->actOnApplication($request->user(), $tutorial, $application, $request->validated());

        return $this->response('Application updated successfully.', [
            'application' => JobApplicationResource::make($result)->resolve($request),
        ]);
    }

    public function myEmployments(Request $request): JsonResponse
    {
        $page = $this->recruitment->myEmployments($request->user());

        return $this->response('Your employment history retrieved successfully.', [
            'employments' => $page->getCollection(),
            'pagination' => $this->pagination($page),
        ]);
    }

    public function centreEmployments(Request $request, Tutorial $tutorial): JsonResponse
    {
        $page = $this->recruitment->centreEmployments($request->user(), $tutorial);

        return $this->response('Centre employments retrieved successfully.', [
            'employments' => $page->getCollection(),
            'pagination' => $this->pagination($page),
        ]);
    }

    public function updateEmployment(UpdateTutorialEmploymentRequest $request, Tutorial $tutorial, int $employment): JsonResponse
    {
        $record = $this->recruitment->updateEmployment($request->user(), $tutorial, $employment, $request->validated());

        return $this->response('Employment updated successfully.', ['employment' => $record]);
    }

    /** @return array{current_page: int, last_page: int, per_page: int, total: int} */
    private function pagination(\Illuminate\Contracts\Pagination\LengthAwarePaginator $page): array
    {
        return [
            'current_page' => $page->currentPage(),
            'last_page' => $page->lastPage(),
            'per_page' => $page->perPage(),
            'total' => $page->total(),
        ];
    }

    /** @param array<string, mixed> $data */
    private function response(string $message, array $data, int $status = 200): JsonResponse
    {
        return response()->json(['success' => true, 'message' => $message, 'data' => $data], $status);
    }
}
