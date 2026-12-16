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
        $tutorial = $tutorial->billingBusiness();
        $current = $this->subscriptions->currentFor($tutorial);
        if ($current?->isEffective() && $current->subscription_plan_id === $plan->getKey() && $current->billing_cycle === $cycle) {
            throw new SubscriptionException('This subscription is already active.');
        }

        if (! $plan->is_active && ! $plan->is_free) {
            throw new SubscriptionException('This subscription plan is not available.');
        }

        $trial = $trial && $plan->trial_days > 0 && ! $tutorial->subscriptions()->where('subscription_plan_id', $plan->getKey())->whereNotNull('trial_ends_at')->exists();
        $price = $plan->priceFor($cycle);
        if ($price === 0 || $trial) {
            return ['subscription' => $this->activate($tutorial, $plan, $cycle, $trial, $actor), 'invoice' => null, 'checkout' => null];
        }

        return DB::transaction(function () use ($tutorial, $plan, $cycle, $price, $current, $actor): array {
            $subscription = $this->replaceCurrent($tutorial, $current, [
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
        if ($invoice->status !== 'pending') {
            throw new SubscriptionException('Only pending invoices can be paid.');
        }

        $provider = $this->providers->provider();
        $payment = SubscriptionPayment::query()->firstOrCreate(
            ['reference' => $invoice->number],
            [
                'uuid' => (string) Str::uuid(),
                'subscription_invoice_id' => $invoice->getKey(),
                'tutorial_id' => $invoice->tutorial_id,
                'provider' => $provider->name(),
                'type' => 'payment',
                'status' => 'pending',
                'amount' => $invoice->amount,
                'currency' => $invoice->currency,
            ],
        );
        $checkout = $provider->initialize($invoice, $actor->email, config('subscriptions.callback_url') ?? url('/'));

        return ['payment' => $payment, 'checkout' => $checkout];
    }

    public function verifyPayment(User $actor, string $reference): SubscriptionPayment
    {
        $payment = SubscriptionPayment::query()->where('reference', $reference)->firstOrFail();
        $this->assertOwner($actor, $payment->tutorial);

        return $this->verify($reference);
    }

    public function verify(string $reference): SubscriptionPayment
    {
        $payment = SubscriptionPayment::query()->where('reference', $reference)->firstOrFail();
        if ($payment->status === 'paid') {
            return $payment;
        }

        $result = $this->providers->provider($payment->provider)->verify($reference);

        return DB::transaction(function () use ($reference, $result): SubscriptionPayment {
            $payment = SubscriptionPayment::query()->where('reference', $reference)->lockForUpdate()->firstOrFail();
            if ($payment->status === 'paid') {
                return $payment;
            }

            $invoice = $payment->invoice()->lockForUpdate()->firstOrFail();
            if ($result['successful'] && ($result['reference'] !== $payment->reference || $result['amount'] !== (int) $invoice->amount || $result['currency'] !== $invoice->currency)) {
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
                $this->activatePending($invoice->subscription);
            } else {
                $invoice->forceFill(['status' => 'failed'])->save();
                $invoice->subscription->forceFill(['status' => Subscription::PAST_DUE, 'grace_ends_at' => now()->addDays($invoice->subscription->plan->grace_days)])->save();
            }

            return $payment->refresh();
        });
    }

    public function activate(Tutorial $tutorial, SubscriptionPlan $plan, string $cycle, bool $trial = false, ?User $actor = null): Subscription
    {
        $this->validateCycle($cycle);
        $tutorial = $tutorial->billingBusiness();

        return DB::transaction(function () use ($tutorial, $plan, $cycle, $trial, $actor): Subscription {
            $current = $this->subscriptions->currentFor($tutorial);
            $subscription = $this->replaceCurrent($tutorial, $current, [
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
        $subscription = $this->subscriptions->currentFor($tutorial->billingBusiness());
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
    }

    public function renew(User $actor, Tutorial $tutorial): array
    {
        $this->assertOwner($actor, $tutorial);
        $tutorial = $tutorial->billingBusiness();
        $subscription = $this->subscriptions->currentFor($tutorial);
        if ($subscription === null || $subscription->plan->is_free) {
            throw new SubscriptionException('This subscription does not require a paid renewal.');
        }

        $start = $subscription->ends_at !== null && $subscription->ends_at->isFuture() ? $subscription->ends_at : now();
        $invoice = DB::transaction(fn (): SubscriptionInvoice => $this->createInvoice($subscription, 'renewal', $subscription->billing_cycle, $subscription->price, $start));

        return ['subscription' => $subscription, 'invoice' => $invoice, 'checkout' => null];
    }

    public function suspend(User $actor, Tutorial $tutorial, string $reason): Subscription
    {
        $this->assertAdministrator($actor);
        $subscription = $this->subscriptions->currentFor($tutorial->billingBusiness());
        if ($subscription === null || ! in_array($subscription->status, [Subscription::ACTIVE, Subscription::TRIALING, Subscription::PAST_DUE, Subscription::GRACE], true)) {
            throw new SubscriptionException('This subscription cannot be suspended.');
        }

        $before = $subscription->only(['status', 'suspended_at', 'suspension_reason']);
        $subscription->forceFill(['status' => Subscription::SUSPENDED, 'suspended_at' => now(), 'suspension_reason' => $reason])->save();
        $this->audit($subscription, 'suspended', $actor, $before, $subscription->only(['status', 'suspended_at', 'suspension_reason']), $reason);

        return $subscription;
    }

    public function reactivate(User $actor, Tutorial $tutorial): Subscription
    {
        $this->assertAdministrator($actor);
        $subscription = $this->subscriptions->currentFor($tutorial->billingBusiness());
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
    }

    public function grant(User $actor, Tutorial $tutorial, SubscriptionPlan $plan, string $cycle, ?array $entitlements = null, ?string $reason = null): Subscription
    {
        $this->assertAdministrator($actor);
        $subscription = $this->activate($tutorial, $plan, $cycle, false, $actor);
        $subscription->forceFill(['custom_entitlements' => $entitlements, 'admin_notes' => $reason])->save();
        $this->audit($subscription, 'granted', $actor, null, ['custom_entitlements' => $entitlements], $reason);

        return $subscription;
    }

    public function revoke(User $actor, Tutorial $tutorial, string $reason): Subscription
    {
        $this->assertAdministrator($actor);
        $subscription = $this->subscriptions->currentFor($tutorial->billingBusiness());
        if ($subscription === null) {
            throw new SubscriptionException('There is no subscription to revoke.');
        }

        $before = $subscription->only(['status']);
        $subscription->forceFill(['status' => Subscription::CANCELLED, 'cancelled_at' => now(), 'cancels_at' => now(), 'admin_notes' => $reason])->save();
        $this->audit($subscription, 'revoked', $actor, $before, ['status' => Subscription::CANCELLED], $reason);

        return $subscription;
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

        $record = SubscriptionWebhookEvent::query()->firstOrCreate(
            ['provider' => $providerName, 'event_id' => $event['event_id']],
            ['event_type' => $event['event_type'], 'payment_reference' => $event['reference'], 'payload' => $payload, 'status' => 'processing'],
        );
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

        $start = $subscription->ends_at !== null && $subscription->ends_at->isFuture() ? $subscription->ends_at : now();
        $trial = $trial && $subscription->plan->trial_days > 0;
        $subscription->forceFill([
            'status' => $trial ? Subscription::TRIALING : Subscription::ACTIVE,
            'starts_at' => $trial ? now() : $start,
            'trial_ends_at' => $trial ? now()->addDays($subscription->plan->trial_days) : null,
            'ends_at' => $trial ? now()->addDays($subscription->plan->trial_days) : $this->periodEnd($start, $subscription->billing_cycle),
            'grace_ends_at' => null,
            'suspended_at' => null,
            'suspension_reason' => null,
            'cancelled_at' => null,
            'cancels_at' => null,
        ])->save();
    }

    private function replaceCurrent(Tutorial $tutorial, ?Subscription $current, array $attributes): Subscription
    {
        if ($current !== null && in_array($current->status, [Subscription::PENDING, Subscription::TRIALING, Subscription::ACTIVE, Subscription::PAST_DUE, Subscription::GRACE, Subscription::SUSPENDED], true)) {
            $current->forceFill(['status' => Subscription::CANCELLED, 'cancelled_at' => now(), 'cancels_at' => now()])->save();
            $this->audit($current, 'superseded', null, ['status' => $current->getOriginal('status')], ['status' => Subscription::CANCELLED]);
        }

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
            'due_at' => now(),
        ]);
    }

    private function markInvoicePaid(SubscriptionInvoice $invoice): void
    {
        if ($invoice->status === 'paid') {
            return;
        }

        $invoice->forceFill(['status' => 'paid', 'paid_at' => now()])->save();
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
        if (! $actor->hasRole('super_admin') && ! $actor->hasPermissionTo('manage subscriptions')) {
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
