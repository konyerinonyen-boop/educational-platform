<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Model;

class ProfessionWorkExperience extends Model
{
    protected $fillable = [
        'profession_profile_id',
        'job_title',
        'organization',
        'description',
        'started_on',
        'ended_on',
        'is_current',
    ];

    protected function casts(): array
    {
        return [
            'started_on' => 'date',
            'ended_on' => 'date',
            'is_current' => 'boolean',
        ];
    }

    public function profile(): BelongsTo
    {
        return $this->belongsTo(ProfessionProfile::class, 'profession_profile_id');
    }
}
