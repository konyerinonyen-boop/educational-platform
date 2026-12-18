<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Model;

class ProfessionProfile extends Model
{
    protected $fillable = [
        'user_id',
        'primary_profession_id',
        'profile_photo_path',
        'headline',
        'bio',
        'years_experience',
        'employment_type',
        'preferred_location',
        'availability',
        'is_job_seeking',
        'cv_path',
        'portfolio_url',
        'linkedin_url',
        'skills',
    ];

    protected function casts(): array
    {
        return [
            'years_experience' => 'integer',
            'is_job_seeking' => 'boolean',
            'skills' => 'array',
        ];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function primaryProfession(): BelongsTo
    {
        return $this->belongsTo(Profession::class, 'primary_profession_id');
    }

    public function professions(): BelongsToMany
    {
        return $this->belongsToMany(Profession::class, 'profession_profile_profession');
    }

    public function qualifications(): HasMany
    {
        return $this->hasMany(ProfessionQualification::class);
    }

    public function workExperiences(): HasMany
    {
        return $this->hasMany(ProfessionWorkExperience::class);
    }
}
