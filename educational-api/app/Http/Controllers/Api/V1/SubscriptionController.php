<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\CancelSubscriptionRequest;
use App\Http\Requests\Api\V1\SubscriptionCheckoutRequest;
use App\Http\Requests\Api\V1\SubscriptionPaymentRequest;
use App\Http\Resources\Api\V1\SubscriptionInvoiceResource;
use App\Http\Resources\Api\V1\SubscriptionPlanResource;
use App\Http\Resources\Api\V1\SubscriptionResource;
use App\Models\SubscriptionPlan;
use App\Models\Tutorial;
use App\Repositories\Contracts\SubscriptionRepositoryInterface;
use App\Services\Subscriptions\EntitlementService;
use App\Services\Subscriptions\SubscriptionService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class SubscriptionController extends Controller
{
    public function __construct(
        private readonly SubscriptionService $subscriptions,
        private readonly SubscriptionRepositoryInterface $repository,
        private readonly EntitlementService $entitlements,
    ) {}

    public function plans(): JsonResponse
    {
        $plans = SubscriptionPlan::query()->where('is_active', true)->with('entitlements')->orderBy('sort_order')->get();

        return $this->response('Subscription plans retrieved successfully.', ['plans' => SubscriptionPlanResource::collection($plans)->resolve()]);
    }

    public function current(Tutorial $tutorial): JsonResponse
    {
        $this->authorizeBusiness($tutorial);
        $subscription = $this->repository->currentFor($tutorial->billingBusiness());

        return $this->response('Current subscription retrieved successfully.', ['subscription' => $subscription === null ? null : SubscriptionResource::make($subscription)->resolve()]);
    }

    public function entitlements(Tutorial $tutorial): JsonResponse
    {
        $this->authorizeBusiness($tutorial);

        return $this->response('Business entitlements retrieved successfully.', $this->entitlements->snapshot($tutorial->billingBusiness()));
    }

    public function dashboard(Tutorial $tutorial): JsonResponse
    {
        $this->authorizeBusiness($tutorial);
        $business = $tutorial->billingBusiness();
        $invoices = $business->subscriptionInvoices()->where('status', 'pending')->with('payments')->latest()->get();

        return $this->response('Subscription dashboard retrieved successfully.', array_merge($this->entitlements->snapshot($business), [
            'outstanding_invoices' => SubscriptionInvoiceResource::collection($invoices)->resolve(),
        ]));
    }

    public function history(Tutorial $tutorial): JsonResponse
    {
        $this->authorizeBusiness($tutorial);

        return $this->response('Subscription history retrieved successfully.', ['subscriptions' => SubscriptionResource::collection($this->repository->historyFor($tutorial->billingBusiness()))->resolve()]);
    }

    public function invoices(Tutorial $tutorial): JsonResponse
    {
        $this->authorizeBusiness($tutorial);
        $page = $this->repository->invoicesFor($tutorial->billingBusiness());

        return $this->response('Invoice history retrieved successfully.', [
            'invoices' => SubscriptionInvoiceResource::collection($page->getCollection())->resolve(),
            'pagination' => ['current_page' => $page->currentPage(), 'last_page' => $page->lastPage(), 'per_page' => $page->perPage(), 'total' => $page->total()],
        ]);
    }

    public function checkout(SubscriptionCheckoutRequest $request, Tutorial $tutorial): JsonResponse
    {
        $this->authorizeOwner($tutorial);
        $attributes = $request->validated();
        $result = $this->subscriptions->checkout($request->user(), $tutorial, SubscriptionPlan::query()->findOrFail($attributes['plan_id']), $attributes['billing_cycle'], (bool) ($attributes['trial'] ?? false));

        return $this->response('Subscription checkout initiated successfully.', $this->checkoutData($result), 201);
    }

    public function initializePayment(Request $request, Tutorial $tutorial, string $invoice): JsonResponse
    {
        $this->authorizeOwner($tutorial);
        $invoice = $tutorial->billingBusiness()->subscriptionInvoices()->where('uuid', $invoice)->firstOrFail();
        $result = $this->subscriptions->initializePayment($request->user(), $invoice);

        return $this->response('Payment checkout initialized successfully.', ['reference' => $result['payment']->reference, 'checkout' => $result['checkout']]);
    }

    public function verifyPayment(SubscriptionPaymentRequest $request, Tutorial $tutorial): JsonResponse
    {
        $this->authorizeOwner($tutorial);
        $payment = $this->subscriptions->verifyPayment($request->user(), $request->validated('reference'));
        if ($payment->tutorial_id !== $tutorial->billingBusiness()->getKey()) {
            abort(403, 'You are not authorized to access this subscription.');
        }

        return $this->response($payment->status === 'paid' ? 'Payment verified successfully.' : 'Payment was not successful.', ['payment' => ['reference' => $payment->reference, 'status' => $payment->status, 'verified_at' => $payment->verified_at?->toISOString()]], $payment->status === 'paid' ? 200 : 422);
    }

    public function changePlan(SubscriptionCheckoutRequest $request, Tutorial $tutorial): JsonResponse
    {
        return $this->checkout($request, $tutorial);
    }

    public function cancel(CancelSubscriptionRequest $request, Tutorial $tutorial): JsonResponse
    {
        $subscription = $this->subscriptions->cancel($request->user(), $tutorial, (bool) ($request->validated()['immediately'] ?? false));

        return $this->response('Subscription cancellation saved successfully.', ['subscription' => SubscriptionResource::make($subscription)->resolve()]);
    }

    public function renew(Request $request, Tutorial $tutorial): JsonResponse
    {
        $result = $this->subscriptions->renew($request->user(), $tutorial);

        return $this->response('Subscription renewal invoice created successfully.', $this->checkoutData($result), 201);
    }

    /** @param array{subscription: \App\Models\Subscription, invoice: \App\Models\SubscriptionInvoice|null, checkout: array<string, mixed>|null} $result */
    private function checkoutData(array $result): array
    {
        return [
            'subscription' => SubscriptionResource::make($result['subscription']->load('plan.entitlements'))->resolve(),
            'invoice' => $result['invoice'] === null ? null : SubscriptionInvoiceResource::make($result['invoice'])->resolve(),
            'checkout' => $result['checkout'],
        ];
    }

    private function authorizeBusiness(Tutorial $tutorial): void
    {
        $user = request()->user();
        $business = $tutorial->billingBusiness();
        if ($business->owner_user_id !== $user->getKey() && ! $user->tutorialMemberships()->where('tutorial_id', $business->getKey())->where('status', 'active')->exists()) {
            abort(403, 'You are not authorized to access this business subscription.');
        }
    }

    private function authorizeOwner(Tutorial $tutorial): void
    {
        if ($tutorial->billingBusiness()->owner_user_id !== request()->user()->getKey()) {
            abort(403, 'Only the business owner can manage its subscription.');
        }
    }

    private function response(string $message, array $data, int $status = 200): JsonResponse
    {
        return response()->json(['success' => true, 'message' => $message, 'data' => $data], $status);
    }
}
