<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable(['tutorial_id', 'feature', 'period', 'used', 'version'])]
class SubscriptionUsageCounter extends Model
{
    public function tutorial(): BelongsTo
    {
        return $this->belongsTo(Tutorial::class);
    }
}
