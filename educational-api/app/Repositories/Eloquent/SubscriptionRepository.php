<?php

namespace App\Repositories\Eloquent;

use App\Models\Subscription;
use App\Models\Tutorial;
use App\Repositories\Contracts\SubscriptionRepositoryInterface;
use Illuminate\Contracts\Pagination\LengthAwarePaginator;
use Illuminate\Database\Eloquent\Collection;

class SubscriptionRepository implements SubscriptionRepositoryInterface
{
    public function lockBusiness(Tutorial $tutorial): Tutorial
    {
        return Tutorial::query()
            ->whereKey($tutorial->billingBusiness()->getKey())
            ->lockForUpdate()
            ->firstOrFail();
    }

    public function currentFor(Tutorial $tutorial): ?Subscription
    {
        $subscriptions = $tutorial->billingBusiness()->subscriptions()
            ->with(['plan.entitlements'])
            ->whereIn('status', [
                Subscription::PENDING,
                Subscription::TRIALING,
                Subscription::ACTIVE,
                Subscription::PAST_DUE,
                Subscription::GRACE,
                Subscription::SUSPENDED,
                Subscription::CANCELLED,
                Subscription::EXPIRED,
            ])
            ->orderByDesc('id')
            ->get();

        return $subscriptions->first(fn (Subscription $subscription): bool => $subscription->isEffective())
            ?? $subscriptions->firstWhere('status', Subscription::PENDING)
            ?? $subscriptions->first(fn (Subscription $subscription): bool => in_array(
                $subscription->status,
                [Subscription::SUSPENDED, Subscription::CANCELLED, Subscription::EXPIRED],
                true,
            ));
    }

    public function historyFor(Tutorial $tutorial): Collection
    {
        return $tutorial->billingBusiness()->subscriptions()->with('plan')->latest()->get();
    }

    public function invoicesFor(Tutorial $tutorial, int $perPage = 20): LengthAwarePaginator
    {
        return $tutorial->billingBusiness()->subscriptionInvoices()
            ->with(['subscription.plan', 'payments'])
            ->latest()
            ->paginate($perPage);
    }

    public function dueForExpiration(): Collection
    {
        return Subscription::query()
            ->with(['plan.entitlements', 'tutorial'])
            ->whereIn('status', [Subscription::TRIALING, Subscription::ACTIVE, Subscription::PAST_DUE, Subscription::GRACE])
            ->where(function ($query): void {
                $query->where(function ($query): void {
                    $query->whereNotNull('grace_ends_at')->where('grace_ends_at', '<=', now());
                })->orWhere(function ($query): void {
                    $query->whereNull('grace_ends_at')->whereNotNull('ends_at')->where('ends_at', '<=', now());
                });
            })
            ->get();
    }
}
