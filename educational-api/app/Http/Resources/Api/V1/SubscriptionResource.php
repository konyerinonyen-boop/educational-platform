<?php

namespace App\Http\Resources\Api\V1;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class SubscriptionResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->uuid,
            'business_id' => $this->tutorial_id,
            'plan' => SubscriptionPlanResource::make($this->whenLoaded('plan')),
            'status' => $this->status,
            'effective' => $this->isEffective(),
            'billing_cycle' => $this->billing_cycle,
            'currency' => $this->currency,
            'price' => $this->price,
            'starts_at' => $this->starts_at?->toISOString(),
            'ends_at' => $this->ends_at?->toISOString(),
            'trial_ends_at' => $this->trial_ends_at?->toISOString(),
            'grace_ends_at' => $this->grace_ends_at?->toISOString(),
            'cancelled_at' => $this->cancelled_at?->toISOString(),
            'cancels_at' => $this->cancels_at?->toISOString(),
            'suspended_at' => $this->suspended_at?->toISOString(),
            'suspension_reason' => $this->suspension_reason,
            'custom_entitlements' => $this->when($request->user()?->hasRole('super_admin'), $this->custom_entitlements),
            'created_at' => $this->created_at?->toISOString(),
        ];
    }
}
