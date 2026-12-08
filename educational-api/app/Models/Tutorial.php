<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Tutorial extends Model
{
    protected $fillable = [
        'owner_user_id',
        'name',
        'slug',
        'description',
        'contact_email',
        'contact_phone',
        'address',
        'status',
    ];

    public function owner(): BelongsTo
    {
        return $this->belongsTo(User::class, 'owner_user_id');
    }

    public function memberships(): HasMany
    {
        return $this->hasMany(TutorialMembership::class);
    }

    public function invitations(): HasMany
    {
        return $this->hasMany(TutorialInvitation::class);
    }
}
