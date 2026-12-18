<?php

namespace App\Http\Resources\Api\V1;

use App\Models\ProfessionProfile;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;
use Illuminate\Support\Facades\Storage;

/** @mixin ProfessionProfile */
class ProfessionProfileResource extends JsonResource
{
    /** @return array<string, mixed> */
    public function toArray(Request $request): array
    {
        return [
            'headline' => $this->headline,
            'primary_profession' => $this->whenLoaded('primaryProfession', fn () => [
                'id' => $this->primaryProfession?->id,
                'name' => $this->primaryProfession?->name,
                'category' => $this->primaryProfession?->category,
            ]),
            'professions' => $this->whenLoaded('professions', fn () => $this->professions->map(fn ($profession) => [
                'id' => $profession->id,
                'name' => $profession->name,
                'category' => $profession->category,
            ])->values()),
            'profile_photo_url' => $this->profile_photo_path ? Storage::disk('public')->url($this->profile_photo_path) : null,
            'bio' => $this->bio,
            'qualifications' => $this->whenLoaded('qualifications'),
            'work_experiences' => $this->whenLoaded('workExperiences'),
            'years_experience' => $this->years_experience,
            'skills' => $this->skills ?? [],
            'employment_type' => $this->employment_type,
            'preferred_location' => $this->preferred_location,
            'availability' => $this->availability,
            'is_job_seeking' => $this->is_job_seeking,
            'has_cv' => $this->cv_path !== null,
            'portfolio_url' => $this->portfolio_url,
            'linkedin_url' => $this->linkedin_url,
        ];
    }
}
