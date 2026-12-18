<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Model;

class ProfessionQualification extends Model
{
    protected $fillable = ['profession_profile_id', 'qualification', 'institution', 'year_completed'];

    protected function casts(): array
    {
        return ['year_completed' => 'integer'];
    }

    public function profile(): BelongsTo
    {
        return $this->belongsTo(ProfessionProfile::class, 'profession_profile_id');
    }
}
