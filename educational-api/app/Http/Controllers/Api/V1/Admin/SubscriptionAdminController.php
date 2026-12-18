<?php

namespace App\Http\Controllers\Api\V1\Admin;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\AdminSubscriptionGrantRequest;
use App\Http\Requests\Api\V1\AdminSubscriptionPlanRequest;
use App\Http\Resources\Api\V1\SubscriptionPlanResource;
use App\Http\Resources\Api\V1\SubscriptionResource;
use App\Models\Subscription;
use App\Models\SubscriptionAuditLog;
use App\Models\SubscriptionPlan;
use App\Models\Tutorial;
use App\Services\Subscriptions\SubscriptionService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class SubscriptionAdminController extends Controller
{
    public function __construct(private readonly SubscriptionService $subscriptions) {}

    public function plans(): JsonResponse
    {
        return $this->response('Subscription plans retrieved successfully.', ['plans' => SubscriptionPlanResource::collection(SubscriptionPlan::query()->with('entitlements')->orderBy('sort_order')->get())->resolve()]);
    }

    public function storePlan(AdminSubscriptionPlanRequest $request): JsonResponse
    {
        $plan = DB::transaction(function () use ($request): SubscriptionPlan {
            $plan = SubscriptionPlan::query()->create($request->safe()->except('entitlements'));
            $this->syncEntitlements($plan, $request->validated('entitlements', []));

            return $plan;
        });

        return $this->response('Subscription plan created successfully.', ['plan' => SubscriptionPlanResource::make($plan->load('entitlements'))->resolve()], 201);
    }

    public function updatePlan(AdminSubscriptionPlanRequest $request, SubscriptionPlan $plan): JsonResponse
    {
        DB::transaction(function () use ($request, $plan): void {
            $plan->update($request->safe()->except('entitlements'));
            if ($request->has('entitlements')) {
                $this->syncEntitlements($plan, $request->validated('entitlements', []));
            }
        });

        return $this->response('Subscription plan updated successfully.', ['plan' => SubscriptionPlanResource::make($plan->refresh()->load('entitlements'))->resolve()]);
    }

    public function subscriptions(): JsonResponse
    {
        $subscriptions = Subscription::query()->with(['tutorial', 'plan'])->latest()->paginate(25);

        return $this->response('Subscriptions retrieved successfully.', ['subscriptions' => SubscriptionResource::collection($subscriptions->getCollection())->resolve(), 'pagination' => ['current_page' => $subscriptions->currentPage(), 'last_page' => $subscriptions->lastPage(), 'total' => $subscriptions->total()]]);
    }

    public function history(Tutorial $tutorial): JsonResponse
    {
        return $this->response('Subscription history retrieved successfully.', ['subscriptions' => SubscriptionResource::collection($tutorial->subscriptions()->with('plan')->latest()->get())->resolve()]);
    }

    public function grant(AdminSubscriptionGrantRequest $request, Tutorial $tutorial): JsonResponse
    {
        $subscription = $this->subscriptions->grant($request->user(), $tutorial, SubscriptionPlan::query()->findOrFail($request->validated('plan_id')), $request->validated('billing_cycle'), $request->validated('custom_entitlements'), $request->validated('reason'));

        return $this->response('Subscription granted successfully.', ['subscription' => SubscriptionResource::make($subscription->load('plan'))->resolve()], 201);
    }

    public function revoke(Request $request, Tutorial $tutorial): JsonResponse
    {
        $request->validate(['reason' => ['required', 'string', 'max:1000']]);
        $subscription = $this->subscriptions->revoke($request->user(), $tutorial, $request->validated('reason'));

        return $this->response('Subscription revoked successfully.', ['subscription' => SubscriptionResource::make($subscription)->resolve()]);
    }

    public function suspend(Request $request, Tutorial $tutorial): JsonResponse
    {
        $request->validate(['reason' => ['required', 'string', 'max:1000']]);
        $subscription = $this->subscriptions->suspend($request->user(), $tutorial, $request->validated('reason'));

        return $this->response('Subscription suspended successfully.', ['subscription' => SubscriptionResource::make($subscription)->resolve()]);
    }

    public function reactivate(Request $request, Tutorial $tutorial): JsonResponse
    {
        $subscription = $this->subscriptions->reactivate($request->user(), $tutorial);

        return $this->response('Subscription reactivated successfully.', ['subscription' => SubscriptionResource::make($subscription)->resolve()]);
    }

    public function auditLogs(Tutorial $tutorial): JsonResponse
    {
        $logs = SubscriptionAuditLog::query()->where('tutorial_id', $tutorial->billingBusiness()->getKey())->with('actor:id,name,email')->latest()->get();

        return $this->response('Subscription audit logs retrieved successfully.', ['logs' => $logs]);
    }

    private function syncEntitlements(SubscriptionPlan $plan, array $entitlements): void
    {
        $plan->entitlements()->delete();
        $plan->entitlements()->createMany($entitlements);
    }

    private function response(string $message, array $data, int $status = 200): JsonResponse
    {
        return response()->json(['success' => true, 'message' => $message, 'data' => $data], $status);
    }
}
