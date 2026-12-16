<?php

namespace App\Http\Resources\Api\V1;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class SubscriptionPlanResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'slug' => $this->slug,
            'description' => $this->description,
            'currency' => $this->currency,
            'monthly_price' => $this->monthly_price,
            'annual_price' => $this->annual_price,
            'is_free' => $this->is_free,
            'is_active' => $this->is_active,
            'is_custom' => $this->is_custom,
            'trial_days' => $this->trial_days,
            'grace_days' => $this->grace_days,
            'entitlements' => $this->whenLoaded('entitlements', fn() => $this->entitlements->map(fn($entitlement): array => [
                'feature' => $entitlement->feature,
                'type' => $entitlement->type,
                'enabled' => $entitlement->enabled,
                'limit' => $entitlement->limit,
                'unlimited' => $entitlement->type === 'limit' && $entitlement->enabled && $entitlement->limit === null,
            ])->values()),
        ];
    }
}
