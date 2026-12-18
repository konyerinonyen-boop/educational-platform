<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\SoftDeletes;

class JobVacancy extends Model
{
    use SoftDeletes;

    protected $fillable = [
        'tutorial_id',
        'posted_by',
        'profession_id',
        'title',
        'description',
        'required_qualifications',
        'responsibilities',
        'experience_years',
        'salary_min',
        'salary_max',
        'currency',
        'employment_type',
        'location',
        'work_arrangement',
        'application_deadline',
        'status',
    ];

    protected function casts(): array
    {
        return [
            'required_qualifications' => 'array',
            'experience_years' => 'integer',
            'salary_min' => 'integer',
            'salary_max' => 'integer',
            'application_deadline' => 'datetime',
        ];
    }

    public function tutorial(): BelongsTo
    {
        return $this->belongsTo(Tutorial::class);
    }

    public function poster(): BelongsTo
    {
        return $this->belongsTo(User::class, 'posted_by');
    }

    public function profession(): BelongsTo
    {
        return $this->belongsTo(Profession::class);
    }

    public function applications(): HasMany
    {
        return $this->hasMany(JobApplication::class);
    }
}
