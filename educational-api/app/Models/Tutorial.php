<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\SoftDeletes;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

#[Fillable(['owner_user_id', 'parent_tutorial_id', 'name', 'slug', 'description', 'contact_email', 'contact_phone', 'address', 'status', 'joining_policy'])]
class Tutorial extends Model
{
    use SoftDeletes;

    public function owner(): BelongsTo
    {
        return $this->belongsTo(User::class, 'owner_user_id');
    }

    public function parent(): BelongsTo
    {
        return $this->belongsTo(self::class, 'parent_tutorial_id');
    }

    public function branches(): HasMany
    {
        return $this->hasMany(self::class, 'parent_tutorial_id');
    }

    public function billingBusiness(): self
    {
        $business = $this;
        $visited = [$this->getKey() => true];

        while ($business->parent_tutorial_id !== null) {
            if (isset($visited[$business->parent_tutorial_id])) {
                return $this;
            }

            $visited[$business->parent_tutorial_id] = true;
            $business = $business->parent()->firstOrFail();
        }

        return $business;
    }

    public function memberships(): HasMany
    {
        return $this->hasMany(TutorialMembership::class);
    }

    public function invitations(): HasMany
    {
        return $this->hasMany(TutorialInvitation::class);
    }

    public function subscriptions(): HasMany
    {
        return $this->hasMany(Subscription::class);
    }

    public function subscriptionInvoices(): HasMany
    {
        return $this->hasMany(SubscriptionInvoice::class);
    }

    public function subscriptionPayments(): HasMany
    {
        return $this->hasMany(SubscriptionPayment::class);
    }

    public function subscriptionUsageCounters(): HasMany
    {
        return $this->hasMany(SubscriptionUsageCounter::class);
    }

    public function jobVacancies(): HasMany
    {
        return $this->hasMany(JobVacancy::class);
    }

    public function employments(): HasMany
    {
        return $this->hasMany(TutorialEmployment::class);
    }

    public function activeMemberships(): HasMany
    {
        return $this->memberships()->where('status', 'active');
    }

    public function studentMemberships(): HasMany
    {
        return $this->memberships()->where('role', 'student');
    }

    public function pendingMemberships(): HasMany
    {
        return $this->memberships()->where('status', 'pending');
    }
}
