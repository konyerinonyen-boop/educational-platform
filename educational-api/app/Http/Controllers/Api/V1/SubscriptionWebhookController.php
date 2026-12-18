<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Services\Billing\PaymentProviderManager;
use App\Services\Subscriptions\SubscriptionService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class SubscriptionWebhookController extends Controller
{
    public function __construct(private readonly PaymentProviderManager $providers, private readonly SubscriptionService $subscriptions) {}

    public function __invoke(Request $request, string $provider): JsonResponse
    {
        $paymentProvider = $this->providers->provider($provider);
        if (! $paymentProvider->validWebhookSignature($request->getContent(), $request->header($paymentProvider->webhookSignatureHeader()))) {
            return response()->json(['success' => false, 'message' => 'Invalid webhook signature.', 'data' => null], 401);
        }

        $result = $this->subscriptions->processWebhook($provider, $request->all());

        return response()->json(['success' => true, 'message' => 'Webhook received.', 'data' => ['status' => $result]]);
    }
}
