<?php

namespace App\Http\Resources\Api\V1;

use App\Models\TeacherProfile;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin TeacherProfile */
class TeacherProfileResource extends JsonResource
{
    /**
     * Transform the resource into an array.
     *
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'bio' => $this->bio,
            'qualification' => $this->qualification,
            'years_experience' => $this->years_experience,
            'subjects' => $this->subjects,
            'is_verified' => $this->is_verified,
        ];
    }
}
