<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable(['uuid', 'subscription_invoice_id', 'tutorial_id', 'provider', 'reference', 'provider_reference', 'type', 'status', 'amount', 'currency', 'paid_at', 'failed_at', 'verified_at', 'failure_reason', 'refunded_payment_id', 'provider_payload'])]
class SubscriptionPayment extends Model
{
    protected function casts(): array
    {
        return [
            'paid_at' => 'datetime',
            'failed_at' => 'datetime',
            'verified_at' => 'datetime',
            'provider_payload' => 'array',
        ];
    }

    public function invoice(): BelongsTo
    {
        return $this->belongsTo(SubscriptionInvoice::class, 'subscription_invoice_id');
    }

    public function tutorial(): BelongsTo
    {
        return $this->belongsTo(Tutorial::class);
    }

    public function refundedPayment(): BelongsTo
    {
        return $this->belongsTo(self::class, 'refunded_payment_id');
    }
}
