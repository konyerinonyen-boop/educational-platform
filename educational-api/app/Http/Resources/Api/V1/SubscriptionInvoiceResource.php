<?php

namespace App\Http\Resources\Api\V1;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class SubscriptionInvoiceResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->uuid,
            'number' => $this->number,
            'type' => $this->type,
            'status' => $this->status,
            'amount' => $this->amount,
            'refunded_amount' => $this->refunded_amount,
            'currency' => $this->currency,
            'billing_cycle' => $this->billing_cycle,
            'period_starts_at' => $this->period_starts_at?->toISOString(),
            'period_ends_at' => $this->period_ends_at?->toISOString(),
            'due_at' => $this->due_at?->toISOString(),
            'paid_at' => $this->paid_at?->toISOString(),
            'payments' => $this->whenLoaded('payments', fn() => $this->payments->map(fn($payment): array => [
                'id' => $payment->uuid,
                'provider' => $payment->provider,
                'reference' => $payment->reference,
                'type' => $payment->type,
                'status' => $payment->status,
                'amount' => $payment->amount,
                'currency' => $payment->currency,
                'paid_at' => $payment->paid_at?->toISOString(),
                'failed_at' => $payment->failed_at?->toISOString(),
                'verified_at' => $payment->verified_at?->toISOString(),
                'failure_reason' => $payment->failure_reason,
            ])->values()),
        ];
    }
}
