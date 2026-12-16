<?php

namespace App\Services\Subscriptions;

use App\Exceptions\Subscription\EntitlementExceededException;
use App\Models\PlanEntitlement;
use App\Models\Subscription;
use App\Models\SubscriptionPlan;
use App\Models\SubscriptionUsageCounter;
use App\Models\Tutorial;
use App\Repositories\Contracts\SubscriptionRepositoryInterface;
use Illuminate\Support\Facades\DB;

class EntitlementService
{
    public function __construct(private readonly SubscriptionRepositoryInterface $subscriptions) {}

    public function can(Tutorial $tutorial, string $feature): bool
    {
        $definition = $this->definitions($tutorial)[$feature] ?? null;

        return $definition !== null && ($definition['type'] === 'limit' || $definition['enabled']);
    }

    public function limit(Tutorial $tutorial, string $feature): ?int
    {
        $definition = $this->definitions($tutorial)[$feature] ?? null;
        if ($definition === null || $definition['type'] !== 'limit' || ! $definition['enabled']) {
            return null;
        }

        return $definition['limit'];
    }

    public function isUnlimited(Tutorial $tutorial, string $feature): bool
    {
        $definition = $this->definitions($tutorial)[$feature] ?? null;

        return $definition !== null && $definition['type'] === 'limit' && $definition['enabled'] && $definition['limit'] === null;
    }

    public function usage(Tutorial $tutorial, string $feature, ?string $period = null): int
    {
        $counter = SubscriptionUsageCounter::query()
            ->where('tutorial_id', $tutorial->getKey())
            ->where('feature', $feature)
            ->where('period', $period ?? $this->period($feature))
            ->first();

        return (int) ($counter?->used ?? 0);
    }

    public function synchronize(Tutorial $tutorial, string $feature, int $used, ?string $period = null): void
    {
        SubscriptionUsageCounter::query()->updateOrCreate(
            ['tutorial_id' => $tutorial->getKey(), 'feature' => $feature, 'period' => $period ?? $this->period($feature)],
            ['used' => max(0, $used)],
        );
    }

    public function assertCan(Tutorial $tutorial, string $feature, int $quantity = 1): void
    {
        $definition = $this->definitions($tutorial)[$feature] ?? null;
        if ($definition === null || ! $definition['enabled']) {
            $this->deny($tutorial, $feature, 0, null, sprintf('The %s feature is not available on your current plan.', str_replace('_', ' ', $feature)));
        }

        if ($definition['type'] === 'boolean') {
            return;
        }

        $used = $this->usage($tutorial, $feature);
        $limit = $definition['limit'];
        if ($limit !== null && $used + $quantity > $limit) {
            $this->deny($tutorial, $feature, $used, $limit, sprintf('Your plan allows %d %s. You have used %d.', $limit, str_replace('_', ' ', $feature), $used));
        }
    }

    /**
     * Reserve a limited resource while holding a row lock. This must be called
     * in the same transaction as the resource creation it protects.
     */
    public function reserve(Tutorial $tutorial, string $feature, int $quantity = 1, ?string $period = null): SubscriptionUsageCounter
    {
        if ($quantity < 1) {
            throw new \InvalidArgumentException('Usage quantity must be positive.');
        }

        return DB::transaction(function () use ($tutorial, $feature, $quantity, $period): SubscriptionUsageCounter {
            $business = $tutorial->billingBusiness();
            $definition = $this->definitions($business)[$feature] ?? null;
            $period = $period ?? $this->period($feature);
            $counter = SubscriptionUsageCounter::query()->firstOrCreate(
                ['tutorial_id' => $business->getKey(), 'feature' => $feature, 'period' => $period],
                ['used' => 0],
            );
            $counter = SubscriptionUsageCounter::query()->whereKey($counter->getKey())->lockForUpdate()->firstOrFail();

            if ($definition === null || ! $definition['enabled']) {
                $this->deny($business, $feature, (int) $counter->used, null, sprintf('The %s feature is not available on your current plan.', str_replace('_', ' ', $feature)));
            }

            $limit = $definition['type'] === 'limit' ? $definition['limit'] : null;
            if ($definition['type'] === 'limit' && $limit !== null && $counter->used + $quantity > $limit) {
                $this->deny($business, $feature, (int) $counter->used, $limit, sprintf('Your plan allows %d %s. You have used %d.', $limit, str_replace('_', ' ', $feature), $counter->used));
            }

            $counter->forceFill(['used' => $counter->used + $quantity, 'version' => $counter->version + 1])->save();

            return $counter->refresh();
        });
    }

    public function release(Tutorial $tutorial, string $feature, int $quantity = 1, ?string $period = null): void
    {
        DB::transaction(function () use ($tutorial, $feature, $quantity, $period): void {
            $counter = SubscriptionUsageCounter::query()
                ->where('tutorial_id', $tutorial->billingBusiness()->getKey())
                ->where('feature', $feature)
                ->where('period', $period ?? $this->period($feature))
                ->lockForUpdate()
                ->first();

            if ($counter !== null) {
                $counter->forceFill(['used' => max(0, $counter->used - max(1, $quantity)), 'version' => $counter->version + 1])->save();
            }
        });
    }

    /** @return array<string, mixed> */
    public function snapshot(Tutorial $tutorial): array
    {
        $subscription = $this->current($tutorial);
        $plan = $subscription?->plan;
        $features = $this->definitions($tutorial);
        $usage = SubscriptionUsageCounter::query()->where('tutorial_id', $tutorial->getKey())->get();
        $limits = [];
        $booleans = [];

        foreach ($features as $feature => $definition) {
            if ($definition['type'] === 'boolean') {
                $booleans[$feature] = $definition['enabled'];
                continue;
            }

            $counter = $usage->firstWhere('feature', $feature);
            $used = (int) ($counter?->used ?? 0);
            $limit = $definition['enabled'] ? $definition['limit'] : 0;
            $limits[$feature] = [
                'enabled' => $definition['enabled'],
                'used' => $used,
                'limit' => $limit,
                'unlimited' => $definition['enabled'] && $limit === null,
                'remaining' => $limit === null ? null : max(0, $limit - $used),
                'period' => $counter?->period ?? $this->period($feature),
            ];
        }

        $plans = SubscriptionPlan::query()->where('is_active', true)->with('entitlements')->orderBy('sort_order')->get();
        $locked = [];
        $recommendations = [];
        foreach ($features as $feature => $definition) {
            if ($definition['enabled']) {
                continue;
            }

            $recommended = $plans->first(fn(SubscriptionPlan $candidate) => $candidate->entitlements->first(fn(PlanEntitlement $entitlement) => $entitlement->feature === $feature && $entitlement->enabled) !== null);
            $locked[] = ['feature' => $feature, 'recommended_plan' => $this->planSummary($recommended)];
            if ($recommended !== null) {
                $recommendations[$recommended->slug] = $this->planSummary($recommended);
            }
        }

        return [
            'plan' => $this->planSummary($plan),
            'subscription' => $subscription === null ? null : [
                'id' => $subscription->uuid,
                'status' => $subscription->status,
                'effective' => $subscription->isEffective(),
                'billing_cycle' => $subscription->billing_cycle,
                'currency' => $subscription->currency,
                'price' => $subscription->price,
                'starts_at' => $subscription->starts_at?->toISOString(),
                'renews_at' => $subscription->ends_at?->toISOString(),
                'trial_ends_at' => $subscription->trial_ends_at?->toISOString(),
                'grace_ends_at' => $subscription->grace_ends_at?->toISOString(),
                'cancels_at' => $subscription->cancels_at?->toISOString(),
            ],
            'features' => $booleans,
            'limits' => $limits,
            'locked_features' => $locked,
            'upgrade_recommendations' => array_values($recommendations),
        ];
    }

    /** @return array<string, array{type: string, enabled: bool, limit: int|null}> */
    private function definitions(Tutorial $tutorial): array
    {
        $subscription = $this->current($tutorial);
        if ($subscription === null || ! $subscription->isEffective()) {
            return [];
        }

        $definitions = [];
        foreach ($subscription->plan->entitlements as $entitlement) {
            $definitions[$entitlement->feature] = [
                'type' => $entitlement->type,
                'enabled' => $entitlement->enabled,
                'limit' => $entitlement->type === 'limit' ? $entitlement->limit : null,
            ];
        }

        foreach ($subscription->custom_entitlements ?? [] as $feature => $override) {
            if (! is_array($override) || ! isset($override['type']) || ! in_array($override['type'], ['boolean', 'limit'], true)) {
                continue;
            }

            $definitions[$feature] = [
                'type' => $override['type'],
                'enabled' => (bool) ($override['enabled'] ?? false),
                'limit' => $override['type'] === 'limit' && array_key_exists('limit', $override) && $override['limit'] !== null ? (int) $override['limit'] : null,
            ];
        }

        return $definitions;
    }

    private function current(Tutorial $tutorial): ?Subscription
    {
        return $this->subscriptions->currentFor($tutorial);
    }

    private function period(string $feature): string
    {
        return str_starts_with($feature, 'monthly_') ? now()->format('Y-m') : 'lifetime';
    }

    /** @return array{id: int, name: string, slug: string}|null */
    private function planSummary(?SubscriptionPlan $plan): ?array
    {
        return $plan === null ? null : ['id' => $plan->id, 'name' => $plan->name, 'slug' => $plan->slug];
    }

    private function deny(Tutorial $tutorial, string $feature, int $used, ?int $limit, string $message): never
    {
        $snapshot = $this->snapshot($tutorial);
        $recommended = collect($snapshot['upgrade_recommendations'])->first(fn(array $plan) => collect($plan)->isNotEmpty());

        throw new EntitlementExceededException([
            'feature' => $feature,
            'used' => $used,
            'limit' => $limit,
            'remaining' => $limit === null ? null : max(0, $limit - $used),
            'current_plan' => $snapshot['plan'],
            'recommended_plan' => $recommended,
            'message' => $message,
        ]);
    }
}
