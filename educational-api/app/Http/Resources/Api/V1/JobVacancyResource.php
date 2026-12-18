<?php

namespace App\Http\Resources\Api\V1;

use App\Models\JobVacancy;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin JobVacancy */
class JobVacancyResource extends JsonResource
{
    /** @return array<string, mixed> */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'title' => $this->title,
            'description' => $this->description,
            'required_qualifications' => $this->required_qualifications ?? [],
            'responsibilities' => $this->responsibilities,
            'experience_years' => $this->experience_years,
            'salary_min' => $this->salary_min,
            'salary_max' => $this->salary_max,
            'currency' => $this->currency,
            'employment_type' => $this->employment_type,
            'location' => $this->location,
            'work_arrangement' => $this->work_arrangement,
            'application_deadline' => $this->application_deadline?->toISOString(),
            'status' => $this->status,
            'application_count' => $this->whenCounted('applications'),
            'profession' => $this->whenLoaded('profession', fn () => [
                'id' => $this->profession?->id,
                'name' => $this->profession?->name,
                'category' => $this->profession?->category,
            ]),
            'tutorial' => $this->whenLoaded('tutorial', fn () => [
                'id' => $this->tutorial?->id,
                'name' => $this->tutorial?->name,
                'slug' => $this->tutorial?->slug,
            ]),
            'created_at' => $this->created_at?->toISOString(),
        ];
    }
}
