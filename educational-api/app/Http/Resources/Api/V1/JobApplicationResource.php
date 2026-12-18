<?php

namespace App\Http\Resources\Api\V1;

use App\Models\JobApplication;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin JobApplication */
class JobApplicationResource extends JsonResource
{
    /** @return array<string, mixed> */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'status' => $this->status,
            'cover_letter' => $this->cover_letter,
            'review_notes' => $this->review_notes,
            'submitted_at' => $this->submitted_at?->toISOString(),
            'withdrawn_at' => $this->withdrawn_at?->toISOString(),
            'offer_salary' => $this->offer_salary,
            'offer_expires_at' => $this->offer_expires_at?->toISOString(),
            'hired_at' => $this->hired_at?->toISOString(),
            'cv_download_url' => $this->cv_path ? route('api.v1.job-applications.cv', $this->id) : null,
            'vacancy' => $this->whenLoaded('vacancy', fn () => JobVacancyResource::make($this->vacancy)),
            'applicant' => $this->whenLoaded('applicant', fn () => [
                'id' => $this->applicant?->id,
                'name' => $this->applicant?->full_name,
                'email' => $this->applicant?->email,
                'phone' => $this->applicant?->phone,
                'profession_profile' => $this->applicant?->professionProfile === null
                    ? null
                    : ProfessionProfileResource::make($this->applicant->professionProfile),
            ]),
            'interviews' => $this->whenLoaded('interviews'),
        ];
    }
}
