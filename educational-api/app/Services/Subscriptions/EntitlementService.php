<?php

namespace App\Services\Subscriptions;

use App\Exceptions\Subscription\EntitlementExceededException;
use App\Models\PlanEntitlement;
use App\Models\Subscription;
use App\Models\SubscriptionPlan;
use App\Models\SubscriptionUsageCounter;
use App\Models\Tutorial;
use App\Models\TutorialMembership;
use App\Repositories\Contracts\SubscriptionRepositoryInterface;
use Illuminate\Support\Facades\DB;

class EntitlementService
{
    public function __construct(private readonly SubscriptionRepositoryInterface $subscriptions) {}

    public function can(Tutorial $tutorial, string $feature): bool
    {
        $definition = $this->definitions($tutorial)[$feature] ?? null;
        if ($definition === null || ! $definition['enabled']) {
            return false;
        }

        if ($definition['type'] === 'boolean' || $definition['limit'] === null) {
            return true;
        }

        return $this->usage($tutorial, $feature) < $definition['limit'];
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
        $business = $tutorial->billingBusiness();
        $counter = SubscriptionUsageCounter::query()
            ->where('tutorial_id', $business->getKey())
            ->where('feature', $feature)
            ->where('period', $period ?? $this->period($feature))
            ->first();

        return (int) ($counter?->used ?? 0);
    }

    public function synchronize(Tutorial $tutorial, string $feature, int $used, ?string $period = null): void
    {
        $business = $tutorial->billingBusiness();
        DB::transaction(function () use ($business, $feature, $used, $period): void {
            Tutorial::query()->whereKey($business->getKey())->lockForUpdate()->firstOrFail();
            $counter = SubscriptionUsageCounter::query()->firstOrCreate(
                [
                    'tutorial_id' => $business->getKey(),
                    'feature' => $feature,
                    'period' => $period ?? $this->period($feature),
                ],
                ['used' => max(0, $used)],
            );
            $counter->forceFill(['used' => max(0, $used), 'version' => $counter->version + 1])->save();
        });
    }

    /**
     * Synchronize and reserve a tutorial membership as a unique business-level user.
     *
     * @param  list<string>  $roles
     */
    public function reserveMembership(Tutorial $tutorial, TutorialMembership $membership, string $feature, array $roles): void
    {
        $business = $tutorial->billingBusiness();
        Tutorial::query()->whereKey($business->getKey())->lockForUpdate()->firstOrFail();
        $subscription = $this->current($business);
        if ($subscription === null || ! $subscription->isEffective()) {
            return;
        }

        $tutorialIds = $this->businessTutorialIds($business);
        $alreadyCounted = TutorialMembership::query()
            ->whereIn('tutorial_id', $tutorialIds)
            ->where('user_id', $membership->user_id)
            ->whereIn('role', $roles)
            ->where('status', 'active')
            ->where('id', '!=', $membership->getKey())
            ->exists();
        $countQuery = TutorialMembership::query()
            ->whereIn('tutorial_id', $tutorialIds)
            ->whereIn('role', $roles)
            ->where('status', 'active')
            ->when(! $alreadyCounted, fn ($query) => $query->where('user_id', '!=', $membership->user_id));
        $this->synchronize($business, $feature, (int) $countQuery->distinct()->count('user_id'));

        if (! $alreadyCounted) {
            $this->reserve($business, $feature, 1, null, 'user', (int) $membership->user_id);
        }
    }

    /**
     * Release a membership's business-level reservation only when no other matching active membership remains.
     *
     * @param  list<string>  $roles
     */
    public function releaseMembership(Tutorial $tutorial, TutorialMembership $membership, string $feature, array $roles): void
    {
        DB::transaction(function () use ($tutorial, $membership, $feature, $roles): void {
            $business = $tutorial->billingBusiness();
            Tutorial::query()->whereKey($business->getKey())->lockForUpdate()->firstOrFail();
            $tutorialIds = $this->businessTutorialIds($business);
            $anotherActiveMembershipExists = TutorialMembership::query()
                ->whereIn('tutorial_id', $tutorialIds)
                ->where('user_id', $membership->user_id)
                ->whereIn('role', $roles)
                ->where('status', 'active')
                ->where('id', '!=', $membership->getKey())
                ->exists();

            if (! $anotherActiveMembershipExists) {
                $this->release($business, $feature, 1, null, 'user', (int) $membership->user_id);
            }
        });
    }

    public function assertCan(Tutorial $tutorial, string $feature, int $quantity = 1): void
    {
        if ($quantity < 1) {
            throw new \InvalidArgumentException('Usage quantity must be positive.');
        }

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
     * Reserve a limited resource while holding a business and counter row lock.
     * When a resource identity is supplied, repeated reservations are idempotent.
     * Call inside the transaction that creates the protected resource.
     */
    public function reserve(
        Tutorial $tutorial,
        string $feature,
        int $quantity = 1,
        ?string $period = null,
        ?string $resourceType = null,
        ?int $resourceId = null,
    ): SubscriptionUsageCounter {
        if ($quantity < 1) {
            throw new \InvalidArgumentException('Usage quantity must be positive.');
        }
        if (($resourceType === null) !== ($resourceId === null)) {
            throw new \InvalidArgumentException('A resource type and ID must be provided together.');
        }

        return DB::transaction(function () use ($tutorial, $feature, $quantity, $period, $resourceType, $resourceId): SubscriptionUsageCounter {
            $business = $tutorial->billingBusiness();
            Tutorial::query()->whereKey($business->getKey())->lockForUpdate()->firstOrFail();
            $definition = $this->definitions($business)[$feature] ?? null;
            $period = $period ?? $this->period($feature);
            if ($definition === null || ! $definition['enabled']) {
                $this->deny($business, $feature, 0, null, sprintf('The %s feature is not available on your current plan.', str_replace('_', ' ', $feature)));
            }
            if ($definition['type'] !== 'limit') {
                throw new \InvalidArgumentException('Usage reservations require a limit entitlement.');
            }

            $counter = SubscriptionUsageCounter::query()->firstOrCreate(
                ['tutorial_id' => $business->getKey(), 'feature' => $feature, 'period' => $period],
                ['used' => 0],
            );
            $counter = SubscriptionUsageCounter::query()->whereKey($counter->getKey())->lockForUpdate()->firstOrFail();

            $reservation = null;
            if ($resourceType !== null && $resourceId !== null) {
                $reservation = DB::table('subscription_usage_reservations')
                    ->where('tutorial_id', $business->getKey())
                    ->where('feature', $feature)
                    ->where('period', $period)
                    ->where('resource_type', $resourceType)
                    ->where('resource_id', $resourceId)
                    ->lockForUpdate()
                    ->first();

                if ($reservation !== null && $reservation->released_at === null) {
                    return $counter;
                }
            }

            $limit = $definition['limit'];
            if ($limit !== null && $counter->used + $quantity > $limit) {
                $this->deny($business, $feature, (int) $counter->used, $limit, sprintf('Your plan allows %d %s. You have used %d.', $limit, str_replace('_', ' ', $feature), $counter->used));
            }

            if ($resourceType !== null && $resourceId !== null) {
                if ($reservation === null) {
                    DB::table('subscription_usage_reservations')->insert([
                        'tutorial_id' => $business->getKey(),
                        'feature' => $feature,
                        'period' => $period,
                        'resource_type' => $resourceType,
                        'resource_id' => $resourceId,
                        'quantity' => $quantity,
                        'released_at' => null,
                        'created_at' => now(),
                        'updated_at' => now(),
                    ]);
                } else {
                    DB::table('subscription_usage_reservations')
                        ->where('id', $reservation->id)
                        ->update([
                            'quantity' => $quantity,
                            'released_at' => null,
                            'updated_at' => now(),
                        ]);
                }
            }

            $counter->forceFill(['used' => $counter->used + $quantity, 'version' => $counter->version + 1])->save();

            return $counter->refresh();
        });
    }

    public function release(
        Tutorial $tutorial,
        string $feature,
        int $quantity = 1,
        ?string $period = null,
        ?string $resourceType = null,
        ?int $resourceId = null,
    ): void {
        if (($resourceType === null) !== ($resourceId === null)) {
            throw new \InvalidArgumentException('A resource type and ID must be provided together.');
        }
        if ($quantity < 1) {
            throw new \InvalidArgumentException('Usage quantity must be positive.');
        }
        if ($resourceType === null || $resourceId === null) {
            throw new \InvalidArgumentException('Usage release requires a resource identity to remain idempotent.');
        }

        DB::transaction(function () use ($tutorial, $feature, $quantity, $period, $resourceType, $resourceId): void {
            $business = $tutorial->billingBusiness();
            Tutorial::query()->whereKey($business->getKey())->lockForUpdate()->firstOrFail();
            $period ??= $this->period($feature);

            if ($resourceType !== null && $resourceId !== null) {
                $reservation = DB::table('subscription_usage_reservations')
                    ->where('tutorial_id', $business->getKey())
                    ->where('feature', $feature)
                    ->where('period', $period)
                    ->where('resource_type', $resourceType)
                    ->where('resource_id', $resourceId)
                    ->whereNull('released_at')
                    ->lockForUpdate()
                    ->first();

                if ($reservation === null) {
                    return;
                }

                $quantity = (int) $reservation->quantity;
                DB::table('subscription_usage_reservations')
                    ->where('id', $reservation->id)
                    ->update(['released_at' => now(), 'updated_at' => now()]);
            }

            $counter = SubscriptionUsageCounter::query()
                ->where('tutorial_id', $business->getKey())
                ->where('feature', $feature)
                ->where('period', $period)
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
        $tutorial = $tutorial->billingBusiness();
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

        $plans = SubscriptionPlan::query()->where('is_active', true)->where('is_custom', false)->with('entitlements')->orderBy('sort_order')->get();
        $locked = [];
        $recommendations = [];
        foreach ($features as $feature => $definition) {
            if ($definition['enabled']) {
                continue;
            }

            $recommended = $plans->first(fn (SubscriptionPlan $candidate) => $candidate->entitlements->first(fn (PlanEntitlement $entitlement) => $entitlement->feature === $feature && $entitlement->enabled) !== null);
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
        $tutorial = $tutorial->billingBusiness();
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
        return $this->subscriptions->currentFor($tutorial->billingBusiness());
    }

    private function period(string $feature): string
    {
        return str_starts_with($feature, 'monthly_') ? now()->format('Y-m') : 'lifetime';
    }

    /** @return list<int> */
    private function businessTutorialIds(Tutorial $business): array
    {
        $tutorialIds = [(int) $business->getKey()];
        $pendingIds = $tutorialIds;

        while ($pendingIds !== []) {
            $children = Tutorial::query()->whereIn('parent_tutorial_id', $pendingIds)->pluck('id')->map(fn ($id): int => (int) $id)->all();
            $pendingIds = array_values(array_diff($children, $tutorialIds));
            $tutorialIds = array_merge($tutorialIds, $pendingIds);
        }

        return $tutorialIds;
    }

    /** @return array{id: int, name: string, slug: string}|null */
    private function planSummary(?SubscriptionPlan $plan): ?array
    {
        return $plan === null ? null : ['id' => $plan->id, 'name' => $plan->name, 'slug' => $plan->slug];
    }

    private function deny(Tutorial $tutorial, string $feature, int $used, ?int $limit, string $message): never
    {
        $snapshot = $this->snapshot($tutorial);
        $recommended = collect($snapshot['upgrade_recommendations'])->first(fn (array $plan) => collect($plan)->isNotEmpty());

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
