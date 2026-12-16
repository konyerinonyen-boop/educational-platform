<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

#[Fillable(['name', 'slug', 'description', 'currency', 'monthly_price', 'annual_price', 'is_free', 'is_active', 'is_custom', 'trial_days', 'grace_days', 'sort_order', 'metadata'])]
class SubscriptionPlan extends Model
{
    protected function casts(): array
    {
        return [
            'is_free' => 'boolean',
            'is_active' => 'boolean',
            'is_custom' => 'boolean',
            'metadata' => 'array',
        ];
    }

    public function entitlements(): HasMany
    {
        return $this->hasMany(PlanEntitlement::class);
    }

    public function subscriptions(): HasMany
    {
        return $this->hasMany(Subscription::class);
    }

    public function priceFor(string $cycle): int
    {
        return (int) ($cycle === 'annual' ? $this->annual_price : $this->monthly_price);
    }
}
