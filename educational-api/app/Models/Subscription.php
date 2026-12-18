<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

#[Fillable(['uuid', 'tutorial_id', 'subscription_plan_id', 'status', 'billing_cycle', 'price', 'currency', 'starts_at', 'ends_at', 'trial_ends_at', 'grace_ends_at', 'cancelled_at', 'cancels_at', 'suspended_at', 'suspension_reason', 'custom_entitlements', 'admin_notes', 'granted_by'])]
class Subscription extends Model
{
    public const PENDING = 'pending';

    public const FAILED = 'failed';

    public const TRIALING = 'trialing';

    public const ACTIVE = 'active';

    public const PAST_DUE = 'past_due';

    public const GRACE = 'grace';

    public const SUSPENDED = 'suspended';

    public const CANCELLED = 'cancelled';

    public const EXPIRED = 'expired';

    public const BILLING_CYCLES = ['monthly', 'annual'];

    public const TRANSITIONS = [
        self::PENDING => [self::TRIALING, self::ACTIVE, self::FAILED, self::CANCELLED, self::EXPIRED],
        self::FAILED => [],
        self::TRIALING => [self::ACTIVE, self::PAST_DUE, self::GRACE, self::SUSPENDED, self::CANCELLED, self::EXPIRED],
        self::ACTIVE => [self::PAST_DUE, self::GRACE, self::SUSPENDED, self::CANCELLED, self::EXPIRED],
        self::PAST_DUE => [self::ACTIVE, self::GRACE, self::SUSPENDED, self::CANCELLED, self::EXPIRED],
        self::GRACE => [self::ACTIVE, self::SUSPENDED, self::CANCELLED, self::EXPIRED],
        self::SUSPENDED => [self::ACTIVE, self::GRACE, self::CANCELLED, self::EXPIRED],
        self::CANCELLED => [self::ACTIVE, self::TRIALING],
        self::EXPIRED => [self::ACTIVE, self::TRIALING],
    ];

    protected function casts(): array
    {
        return [
            'starts_at' => 'datetime',
            'ends_at' => 'datetime',
            'trial_ends_at' => 'datetime',
            'grace_ends_at' => 'datetime',
            'cancelled_at' => 'datetime',
            'cancels_at' => 'datetime',
            'suspended_at' => 'datetime',
            'custom_entitlements' => 'array',
        ];
    }

    public function tutorial(): BelongsTo
    {
        return $this->belongsTo(Tutorial::class);
    }

    public function plan(): BelongsTo
    {
        return $this->belongsTo(SubscriptionPlan::class, 'subscription_plan_id');
    }

    public function invoices(): HasMany
    {
        return $this->hasMany(SubscriptionInvoice::class);
    }

    public function grants(): BelongsTo
    {
        return $this->belongsTo(User::class, 'granted_by');
    }

    public function isEffective(): bool
    {
        if (! in_array($this->status, [self::TRIALING, self::ACTIVE, self::PAST_DUE, self::GRACE], true)) {
            return false;
        }

        $now = now();
        if ($this->starts_at !== null && $this->starts_at->isAfter($now)) {
            return false;
        }

        if ($this->status === self::PAST_DUE) {
            return $this->grace_ends_at === null || $this->grace_ends_at->isAfter($now);
        }

        if ($this->status === self::GRACE) {
            return $this->grace_ends_at !== null && $this->grace_ends_at->isAfter($now);
        }

        if ($this->ends_at !== null && $this->ends_at->isPast()) {
            return $this->grace_ends_at !== null && $this->grace_ends_at->isAfter($now);
        }

        return true;
    }
}
