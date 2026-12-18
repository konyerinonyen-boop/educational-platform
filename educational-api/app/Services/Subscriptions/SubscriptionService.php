<?php

namespace App\Services\Subscriptions;

use App\Exceptions\Subscription\PaymentVerificationException;
use App\Exceptions\Subscription\SubscriptionException;
use App\Models\Subscription;
use App\Models\SubscriptionAuditLog;
use App\Models\SubscriptionInvoice;
use App\Models\SubscriptionPayment;
use App\Models\SubscriptionPlan;
use App\Models\SubscriptionWebhookEvent;
use App\Models\Tutorial;
use App\Models\User;
use App\Repositories\Contracts\SubscriptionRepositoryInterface;
use App\Services\Billing\PaymentProviderManager;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

class SubscriptionService
{
    public function __construct(
        private readonly SubscriptionRepositoryInterface $subscriptions,
        private readonly PaymentProviderManager $providers,
    ) {}

    public function checkout(User $actor, Tutorial $tutorial, SubscriptionPlan $plan, string $cycle, bool $trial = false): array
    {
        $this->validateCycle($cycle);
        $this->assertOwner($actor, $tutorial);

        return DB::transaction(function () use ($tutorial, $plan, $cycle, $trial, $actor): array {
            $tutorial = $this->subscriptions->lockBusiness($tutorial);
            $plan = SubscriptionPlan::query()->whereKey($plan->getKey())->lockForUpdate()->firstOrFail();
            if ($plan->is_custom) {
                throw new SubscriptionException('Custom plans require an administrator-approved commercial arrangement.', 403);
            }
            if (! $plan->is_active) {
                throw new SubscriptionException('This subscription plan is not available.');
            }

            $price = $plan->priceFor($cycle);
            if ($price === 0 && ! $plan->is_free) {
                throw new SubscriptionException('Zero-priced plans must be explicitly configured as free plans.');
            }

            $current = $this->subscriptions->currentFor($tutorial);
            if ($current?->isEffective() && $current->subscription_plan_id === $plan->getKey() && $current->billing_cycle === $cycle) {
                throw new SubscriptionException('This subscription is already active.');
            }
            $this->expireAbandonedCheckouts($tutorial);
            if ($tutorial->subscriptions()->where('status', Subscription::PENDING)->exists()) {
                throw new SubscriptionException('A subscription checkout is already pending for this business.');
            }
            $current = $this->subscriptions->currentFor($tutorial);

            $trial = $trial && $plan->trial_days > 0 && ! $tutorial->subscriptions()->where('subscription_plan_id', $plan->getKey())->whereNotNull('trial_ends_at')->exists();
            if ($plan->is_free || $trial) {
                return ['subscription' => $this->activate($tutorial, $plan, $cycle, $trial, $actor), 'invoice' => null, 'checkout' => null];
            }
            if ($price < 1) {
                throw new SubscriptionException('The selected plan cannot be activated through self-service checkout.');
            }

            $subscription = $tutorial->subscriptions()->create([
                'uuid' => (string) Str::uuid(),
                'subscription_plan_id' => $plan->getKey(),
                'status' => Subscription::PENDING,
                'billing_cycle' => $cycle,
                'price' => $price,
                'currency' => $plan->currency,
                'granted_by' => $actor->getKey(),
            ]);
            $invoice = $this->createInvoice($subscription, $current === null ? 'initial' : 'change', $cycle, $price);
            $this->audit($subscription, 'checkout_initiated', $actor, null, ['plan' => $plan->slug, 'cycle' => $cycle]);

            return ['subscription' => $subscription, 'invoice' => $invoice, 'checkout' => null];
        });
    }

    public function initializePayment(User $actor, SubscriptionInvoice $invoice): array
    {
        $this->assertOwner($actor, $invoice->tutorial);
        $invoice = SubscriptionInvoice::query()->whereKey($invoice->getKey())->with('subscription')->firstOrFail();
        if ($invoice->status !== 'pending') {
            throw new SubscriptionException('Only pending invoices can be paid.');
        }

        $provider = $this->providers->provider();
        $payment = DB::transaction(function () use ($invoice, $provider): SubscriptionPayment {
            $business = $this->subscriptions->lockBusiness($invoice->tutorial);
            $lockedInvoice = SubscriptionInvoice::query()->whereKey($invoice->getKey())->lockForUpdate()->firstOrFail();
            $this->assertInvoiceBelongsToBusiness($lockedInvoice, $business);
            if ($lockedInvoice->status !== 'pending' || ($lockedInvoice->due_at !== null && $lockedInvoice->due_at->isPast())) {
                throw new SubscriptionException('Only pending invoices can be paid.');
            }

            return SubscriptionPayment::query()->firstOrCreate(
                ['reference' => $lockedInvoice->number],
                [
                    'uuid' => (string) Str::uuid(),
                    'subscription_invoice_id' => $lockedInvoice->getKey(),
                    'tutorial_id' => $lockedInvoice->tutorial_id,
                    'provider' => $provider->name(),
                    'type' => 'payment',
                    'status' => 'pending',
                    'amount' => $lockedInvoice->amount,
                    'currency' => $lockedInvoice->currency,
                ],
            );
        });
        $checkout = $provider->initialize($invoice, $actor->email, config('subscriptions.callback_url') ?? url('/'));

        return ['payment' => $payment, 'checkout' => $checkout];
    }

    public function verifyPayment(User $actor, string $reference, Tutorial $expectedTutorial): SubscriptionPayment
    {
        $payment = SubscriptionPayment::query()->where('reference', $reference)->firstOrFail();
        $this->assertOwner($actor, $payment->tutorial);
        $this->assertOwner($actor, $expectedTutorial);
        if ($payment->tutorial->billingBusiness()->getKey() !== $expectedTutorial->billingBusiness()->getKey()) {
            throw new SubscriptionException('The payment does not belong to this billing business.', 403);
        }

        return $this->verify($reference);
    }

    public function verify(string $reference): SubscriptionPayment
    {
        $payment = SubscriptionPayment::query()->where('reference', $reference)->firstOrFail();
        if ($payment->status === 'paid' || ($payment->status === 'failed' && $payment->verified_at !== null)) {
            return $payment;
        }

        $invoice = $payment->invoice()->with('subscription.tutorial')->firstOrFail();
        $business = $invoice->tutorial->billingBusiness();
        $this->assertInvoiceBelongsToBusiness($invoice, $business, $payment);
        $result = $this->providers->provider($payment->provider)->verify($reference);

        return DB::transaction(function () use ($reference, $result, $business): SubscriptionPayment {
            $business = $this->subscriptions->lockBusiness($business);
            $payment = SubscriptionPayment::query()->where('reference', $reference)->lockForUpdate()->firstOrFail();
            if ($payment->status === 'paid' || ($payment->status === 'failed' && $payment->verified_at !== null)) {
                return $payment;
            }

            $invoice = $payment->invoice()->lockForUpdate()->firstOrFail();
            $this->assertInvoiceBelongsToBusiness($invoice, $business, $payment);
            if ($result['successful'] && $invoice->status === 'voided') {
                throw new PaymentVerificationException('This invoice has expired. Contact support before attempting another payment.');
            }
            if ($result['reference'] !== $payment->reference
                || ($result['successful'] && ($result['amount'] !== (int) $invoice->amount || $result['currency'] !== $invoice->currency))) {
                throw new PaymentVerificationException('The verified payment does not match the invoice.');
            }

            $payment->forceFill([
                'status' => $result['successful'] ? 'paid' : 'failed',
                'provider_reference' => $result['provider_reference'],
                'paid_at' => $result['successful'] ? now() : null,
                'failed_at' => $result['successful'] ? null : now(),
                'verified_at' => now(),
                'failure_reason' => $result['successful'] ? null : $result['failure_reason'],
                'provider_payload' => $result['payload'],
            ])->save();

            if ($result['successful']) {
                $this->markInvoicePaid($invoice);
                if ($invoice->type === 'renewal') {
                    $this->applyRenewal($invoice);
                } else {
                    $this->activatePending($invoice->subscription);
                }
            } else {
                $invoice->forceFill(['status' => 'failed'])->save();
                if ($invoice->type === 'renewal') {
                    $invoice->subscription->forceFill([
                        'status' => Subscription::PAST_DUE,
                        'grace_ends_at' => now()->addDays($invoice->subscription->plan->grace_days),
                    ])->save();
                } else {
                    $invoice->subscription->forceFill(['status' => Subscription::FAILED])->save();
                }
            }

            return $payment->refresh();
        });
    }

    public function activate(Tutorial $tutorial, SubscriptionPlan $plan, string $cycle, bool $trial = false, ?User $actor = null): Subscription
    {
        $this->validateCycle($cycle);
        $tutorial = $tutorial->billingBusiness();

        return DB::transaction(function () use ($tutorial, $plan, $cycle, $trial, $actor): Subscription {
            $tutorial = $this->subscriptions->lockBusiness($tutorial);
            $plan = SubscriptionPlan::query()->whereKey($plan->getKey())->lockForUpdate()->firstOrFail();
            if ($actor !== null
                && $tutorial->owner_user_id !== $actor->getKey()
                && ! $actor->hasAnyRole(['super_admin', 'platform_admin'])
                && ! $actor->hasPermissionTo('manage subscriptions')) {
                throw new SubscriptionException('You are not authorized to activate a business subscription.', 403);
            }
            if ($plan->is_custom && ($actor === null || (! $actor->hasAnyRole(['super_admin', 'platform_admin']) && ! $actor->hasPermissionTo('manage subscriptions')))) {
                throw new SubscriptionException('Custom plans can only be assigned by an authorized administrator.', 403);
            }
            $subscription = $this->replaceCurrent($tutorial, [
                'subscription_plan_id' => $plan->getKey(),
                'status' => Subscription::PENDING,
                'billing_cycle' => $cycle,
                'price' => $plan->priceFor($cycle),
                'currency' => $plan->currency,
                'granted_by' => $actor?->getKey(),
            ]);
            $this->activatePending($subscription, $trial);
            $this->audit($subscription, 'activated', $actor, null, ['plan' => $plan->slug, 'cycle' => $cycle, 'trial' => $trial]);

            return $subscription->refresh();
        });
    }

    public function changePlan(User $actor, Tutorial $tutorial, SubscriptionPlan $plan, string $cycle): array
    {
        $this->assertOwner($actor, $tutorial);

        return $this->checkout($actor, $tutorial, $plan, $cycle);
    }

    public function cancel(User $actor, Tutorial $tutorial, bool $immediately = false): Subscription
    {
        $this->assertOwner($actor, $tutorial);

        return DB::transaction(function () use ($actor, $tutorial, $immediately): Subscription {
            $business = $this->subscriptions->lockBusiness($tutorial);
            $subscription = $this->subscriptions->currentFor($business);
            if ($subscription === null || ! in_array($subscription->status, [Subscription::TRIALING, Subscription::ACTIVE, Subscription::PAST_DUE, Subscription::GRACE, Subscription::SUSPENDED], true)) {
                throw new SubscriptionException('There is no subscription to cancel.');
            }

            $before = $subscription->only(['status', 'cancelled_at', 'cancels_at']);
            $subscription->forceFill([
                'status' => $immediately ? Subscription::CANCELLED : $subscription->status,
                'cancelled_at' => now(),
                'cancels_at' => $immediately ? now() : $subscription->ends_at,
            ])->save();
            $this->audit($subscription, $immediately ? 'cancelled_immediately' : 'cancellation_scheduled', $actor, $before, $subscription->only(['status', 'cancelled_at', 'cancels_at']));

            return $subscription;
        });
    }

    public function renew(User $actor, Tutorial $tutorial): array
    {
        $this->assertOwner($actor, $tutorial);
        [$subscription, $invoice] = DB::transaction(function () use ($tutorial): array {
            $tutorial = $this->subscriptions->lockBusiness($tutorial);
            $this->expireAbandonedCheckouts($tutorial);
            if ($tutorial->subscriptions()->where('status', Subscription::PENDING)->exists()) {
                throw new SubscriptionException('A plan change is pending; complete or allow it to expire before renewing.');
            }
            $subscription = $this->subscriptions->currentFor($tutorial);
            if ($subscription === null || $subscription->plan->is_free || ! in_array($subscription->status, [
                Subscription::ACTIVE,
                Subscription::TRIALING,
                Subscription::PAST_DUE,
                Subscription::GRACE,
                Subscription::EXPIRED,
            ], true)) {
                throw new SubscriptionException('This subscription does not require a paid renewal.');
            }

            $start = $subscription->ends_at !== null && ($subscription->ends_at->isFuture() || $subscription->isEffective())
                ? $subscription->ends_at->copy()
                : now();
            $end = $this->periodEnd($start, $subscription->billing_cycle);
            $existingInvoice = $subscription->invoices()
                ->where('type', 'renewal')
                ->where('period_starts_at', $start)
                ->where('period_ends_at', $end)
                ->first();

            if ($existingInvoice !== null) {
                if ($existingInvoice->status === 'pending') {
                    return [$subscription, $existingInvoice];
                }

                throw new SubscriptionException('A renewal invoice already exists for this billing period.');
            }

            return [$subscription, $this->createInvoice($subscription, 'renewal', $subscription->billing_cycle, $subscription->price, $start)];
        });

        return ['subscription' => $subscription, 'invoice' => $invoice, 'checkout' => null];
    }

    public function suspend(User $actor, Tutorial $tutorial, string $reason): Subscription
    {
        $this->assertAdministrator($actor);

        return DB::transaction(function () use ($actor, $tutorial, $reason): Subscription {
            $business = $this->subscriptions->lockBusiness($tutorial);
            $subscription = $this->subscriptions->currentFor($business);
            if ($subscription === null || ! in_array($subscription->status, [Subscription::ACTIVE, Subscription::TRIALING, Subscription::PAST_DUE, Subscription::GRACE], true)) {
                throw new SubscriptionException('This subscription cannot be suspended.');
            }

            $before = $subscription->only(['status', 'suspended_at', 'suspension_reason']);
            $subscription->forceFill(['status' => Subscription::SUSPENDED, 'suspended_at' => now(), 'suspension_reason' => $reason])->save();
            $this->audit($subscription, 'suspended', $actor, $before, $subscription->only(['status', 'suspended_at', 'suspension_reason']), $reason);

            return $subscription;
        });
    }

    public function reactivate(User $actor, Tutorial $tutorial): Subscription
    {
        $this->assertAdministrator($actor);

        return DB::transaction(function () use ($actor, $tutorial): Subscription {
            $business = $this->subscriptions->lockBusiness($tutorial);
            $subscription = $this->subscriptions->currentFor($business);
            if ($subscription === null || ! in_array($subscription->status, [Subscription::SUSPENDED, Subscription::CANCELLED, Subscription::EXPIRED], true)) {
                throw new SubscriptionException('This subscription cannot be reactivated.');
            }

            $before = $subscription->only(['status', 'suspended_at', 'suspension_reason']);
            $subscription->forceFill([
                'status' => Subscription::ACTIVE,
                'suspended_at' => null,
                'suspension_reason' => null,
                'cancelled_at' => null,
                'cancels_at' => null,
                'ends_at' => $subscription->ends_at?->isFuture() ? $subscription->ends_at : now()->addMonth(),
            ])->save();
            $this->audit($subscription, 'reactivated', $actor, $before, $subscription->only(['status', 'ends_at']));

            return $subscription;
        });
    }

    public function grant(User $actor, Tutorial $tutorial, SubscriptionPlan $plan, string $cycle, ?array $entitlements = null, ?string $reason = null): Subscription
    {
        $this->assertAdministrator($actor);
        $subscription = DB::transaction(function () use ($actor, $tutorial, $plan, $cycle, $entitlements, $reason): Subscription {
            $subscription = $this->activate($tutorial, $plan, $cycle, false, $actor);
            $subscription->forceFill(['custom_entitlements' => $entitlements, 'admin_notes' => $reason])->save();
            $this->audit($subscription, 'granted', $actor, null, ['custom_entitlements' => $entitlements], $reason);

            return $subscription;
        });

        return $subscription;
    }

    public function revoke(User $actor, Tutorial $tutorial, string $reason): Subscription
    {
        $this->assertAdministrator($actor);

        return DB::transaction(function () use ($actor, $tutorial, $reason): Subscription {
            $business = $this->subscriptions->lockBusiness($tutorial);
            $subscription = $this->subscriptions->currentFor($business);
            if ($subscription === null) {
                throw new SubscriptionException('There is no subscription to revoke.');
            }

            $before = $subscription->only(['status']);
            $subscription->forceFill(['status' => Subscription::CANCELLED, 'cancelled_at' => now(), 'cancels_at' => now(), 'admin_notes' => $reason])->save();
            $this->audit($subscription, 'revoked', $actor, $before, ['status' => Subscription::CANCELLED], $reason);

            return $subscription;
        });
    }

    public function expireDueSubscriptions(): int
    {
        $expired = 0;
        foreach ($this->subscriptions->dueForExpiration() as $subscription) {
            if ($subscription->isEffective()) {
                continue;
            }

            $subscription->forceFill(['status' => Subscription::EXPIRED])->save();
            $this->audit($subscription, 'expired', null, null, ['status' => Subscription::EXPIRED]);
            $expired++;
        }

        return $expired;
    }

    /** @param array<string, mixed> $payload */
    public function processWebhook(string $providerName, array $payload): string
    {
        $provider = $this->providers->provider($providerName);
        $event = $provider->webhookEvent($payload);
        if ($event === null) {
            return 'ignored';
        }

        $record = DB::transaction(function () use ($providerName, $event, $payload): SubscriptionWebhookEvent {
            DB::table('subscription_webhook_events')->insertOrIgnore([
                'provider' => $providerName,
                'event_id' => $event['event_id'],
                'event_type' => $event['event_type'],
                'payment_reference' => $event['reference'],
                'payload' => json_encode($payload, JSON_THROW_ON_ERROR),
                'status' => 'processing',
                'created_at' => now(),
                'updated_at' => now(),
            ]);

            return SubscriptionWebhookEvent::query()
                ->where('provider', $providerName)
                ->where('event_id', $event['event_id'])
                ->lockForUpdate()
                ->firstOrFail();
        });
        if ($record->status === 'processed') {
            return 'duplicate';
        }

        if (! SubscriptionPayment::query()->where('reference', $event['reference'])->exists()) {
            $record->forceFill(['status' => 'ignored', 'processed_at' => now()])->save();

            return 'ignored';
        }

        $this->verify($event['reference']);
        $record->forceFill(['status' => 'processed', 'processed_at' => now()])->save();

        return 'processed';
    }

    private function activatePending(Subscription $subscription, bool $trial = false): void
    {
        $subscription->refresh();
        if (in_array($subscription->status, [Subscription::ACTIVE, Subscription::TRIALING], true) && $subscription->isEffective()) {
            return;
        }

        $business = $this->subscriptions->lockBusiness($subscription->tutorial);
        $current = $this->subscriptions->currentFor($business);
        $start = now();
        $trial = $trial && $subscription->plan->trial_days > 0;
        $subscription->forceFill([
            'status' => $trial ? Subscription::TRIALING : Subscription::ACTIVE,
            'starts_at' => $start,
            'trial_ends_at' => $trial ? $start->copy()->addDays($subscription->plan->trial_days) : null,
            'ends_at' => $trial ? $start->copy()->addDays($subscription->plan->trial_days) : $this->periodEnd($start, $subscription->billing_cycle),
            'grace_ends_at' => null,
            'suspended_at' => null,
            'suspension_reason' => null,
            'cancelled_at' => null,
            'cancels_at' => null,
        ])->save();

        if ($current !== null && $current->getKey() !== $subscription->getKey() && $current->isEffective()) {
            $current->forceFill([
                'status' => Subscription::CANCELLED,
                'cancelled_at' => now(),
                'cancels_at' => now(),
            ])->save();
            $this->audit($current, 'superseded', null, ['status' => $current->getOriginal('status')], ['status' => Subscription::CANCELLED]);
        }
    }

    private function applyRenewal(SubscriptionInvoice $invoice): void
    {
        $invoice->refresh();
        if ($invoice->type !== 'renewal' || $invoice->status !== 'paid') {
            return;
        }

        $subscription = Subscription::query()->whereKey($invoice->subscription_id)->lockForUpdate()->firstOrFail();
        $subscription->forceFill([
            'status' => Subscription::ACTIVE,
            'starts_at' => $invoice->period_starts_at,
            'ends_at' => $invoice->period_ends_at,
            'grace_ends_at' => null,
            'trial_ends_at' => null,
            'cancelled_at' => null,
            'cancels_at' => null,
            'suspended_at' => null,
            'suspension_reason' => null,
        ])->save();
    }

    private function replaceCurrent(Tutorial $tutorial, array $attributes): Subscription
    {
        return $tutorial->subscriptions()->create(array_merge(['uuid' => (string) Str::uuid()], $attributes));
    }

    private function createInvoice(Subscription $subscription, string $type, string $cycle, int $amount, $start = null): SubscriptionInvoice
    {
        $start ??= $subscription->starts_at ?? now();

        return $subscription->invoices()->create([
            'uuid' => (string) Str::uuid(),
            'number' => 'AX-'.now()->format('Ymd').'-'.strtoupper(Str::random(12)),
            'tutorial_id' => $subscription->tutorial_id,
            'type' => $type,
            'status' => 'pending',
            'amount' => $amount,
            'currency' => $subscription->currency,
            'billing_cycle' => $cycle,
            'period_starts_at' => $start,
            'period_ends_at' => $this->periodEnd($start, $cycle),
            'due_at' => now()->addDay(),
        ]);
    }

    private function markInvoicePaid(SubscriptionInvoice $invoice): void
    {
        if ($invoice->status === 'paid') {
            return;
        }

        $invoice->forceFill(['status' => 'paid', 'paid_at' => now()])->save();
    }

    private function assertInvoiceBelongsToBusiness(SubscriptionInvoice $invoice, Tutorial $business, ?SubscriptionPayment $payment = null): void
    {
        $subscription = $invoice->subscription()->firstOrFail();
        if ((int) $invoice->tutorial_id !== (int) $business->getKey()
            || (int) $subscription->tutorial_id !== (int) $business->getKey()
            || ($payment !== null && (int) $payment->tutorial_id !== (int) $business->getKey())) {
            throw new SubscriptionException('The invoice does not belong to this billing business.', 403);
        }
    }

    private function expireAbandonedCheckouts(Tutorial $business): void
    {
        $expiredBefore = now()->subHours((int) config('subscriptions.checkout_expiry_hours', 24));
        $pending = $business->subscriptions()
            ->where('status', Subscription::PENDING)
            ->where('created_at', '<=', $expiredBefore)
            ->with('invoices')
            ->lockForUpdate()
            ->get();

        foreach ($pending as $subscription) {
            foreach ($subscription->invoices->where('status', 'pending') as $invoice) {
                $invoice->forceFill(['status' => 'voided', 'voided_at' => now()])->save();
            }
            $subscription->forceFill(['status' => Subscription::EXPIRED])->save();
        }
    }

    private function periodEnd($start, string $cycle)
    {
        return $start->copy()->{$cycle === 'annual' ? 'addYear' : 'addMonth'}();
    }

    private function validateCycle(string $cycle): void
    {
        if (! in_array($cycle, Subscription::BILLING_CYCLES, true)) {
            throw new SubscriptionException('Choose a valid billing cycle.');
        }
    }

    private function assertOwner(User $actor, Tutorial $tutorial): void
    {
        if ($tutorial->billingBusiness()->owner_user_id !== $actor->getKey()) {
            throw new SubscriptionException('You are not authorized to manage this business subscription.', 403);
        }
    }

    private function assertAdministrator(User $actor): void
    {
        if (! $actor->hasAnyRole(['super_admin', 'platform_admin']) && ! $actor->hasPermissionTo('manage subscriptions')) {
            throw new SubscriptionException('You are not authorized to administer subscriptions.', 403);
        }
    }

    private function audit(Subscription $subscription, string $action, ?User $actor, ?array $before, ?array $after, ?string $reason = null): void
    {
        SubscriptionAuditLog::query()->create([
            'tutorial_id' => $subscription->tutorial_id,
            'subscription_id' => $subscription->getKey(),
            'actor_user_id' => $actor?->getKey(),
            'action' => $action,
            'before' => $before,
            'after' => $after,
            'reason' => $reason,
        ]);
    }
}
