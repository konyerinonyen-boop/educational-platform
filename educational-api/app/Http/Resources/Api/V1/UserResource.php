<?php

namespace App\Http\Resources\Api\V1;

use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin User
 */
class UserResource extends JsonResource
{
    /**
     * Transform the resource into an array.
     *
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'first_name' => $this->first_name,
            'last_name' => $this->last_name,
            'full_name' => $this->full_name,
            'email' => $this->email,
            'status' => $this->status,
            'phone' => $this->phone,
            'email_verified_at' => $this->email_verified_at?->toISOString(),
            'phone_verified_at' => $this->phone_verified_at?->toISOString(),
            'roles' => $this->whenLoaded('roles', fn () => $this->roles->pluck('name')->values()),
            'onboarding_required' => $this->whenLoaded('roles', fn () => $this->roles->isEmpty()),
            'linked_providers' => $this->whenLoaded('socialAccounts', fn () => $this->socialAccounts->pluck('provider')->unique()->values()),
            'student_profile' => StudentProfileResource::make($this->whenLoaded('studentProfile')),
            'teacher_profile' => TeacherProfileResource::make($this->whenLoaded('teacherProfile')),
            'owned_tutorials' => $this->whenLoaded('ownedTutorials', fn () => $this->ownedTutorials->map(fn ($tutorial) => [
                'id' => $tutorial->id,
                'name' => $tutorial->name,
                'slug' => $tutorial->slug,
                'status' => $tutorial->status,
            ])->values()),
            'tutorial_memberships' => $this->whenLoaded('tutorialMemberships', fn () => $this->tutorialMemberships->map(fn ($membership) => [
                'tutorial_id' => $membership->tutorial_id,
                'tutorial_name' => $membership->tutorial?->name,
                'role' => $membership->role,
                'status' => $membership->status,
                'joined_at' => $membership->joined_at?->toISOString(),
            ])->values()),
        ];
    }
}
