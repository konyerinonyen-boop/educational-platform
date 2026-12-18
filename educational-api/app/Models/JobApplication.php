<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Model;

class JobApplication extends Model
{
    protected $fillable = [
        'job_vacancy_id',
        'applicant_id',
        'cv_path',
        'cover_letter',
        'status',
        'review_notes',
        'reviewed_by',
        'submitted_at',
        'withdrawn_at',
        'offer_salary',
        'offer_expires_at',
        'hired_at',
    ];

    protected function casts(): array
    {
        return [
            'submitted_at' => 'datetime',
            'withdrawn_at' => 'datetime',
            'offer_salary' => 'integer',
            'offer_expires_at' => 'datetime',
            'hired_at' => 'datetime',
        ];
    }

    public function vacancy(): BelongsTo
    {
        return $this->belongsTo(JobVacancy::class, 'job_vacancy_id');
    }

    public function applicant(): BelongsTo
    {
        return $this->belongsTo(User::class, 'applicant_id');
    }

    public function reviewer(): BelongsTo
    {
        return $this->belongsTo(User::class, 'reviewed_by');
    }

    public function interviews(): HasMany
    {
        return $this->hasMany(JobApplicationInterview::class);
    }

    public function employment(): HasMany
    {
        return $this->hasMany(TutorialEmployment::class);
    }
}
