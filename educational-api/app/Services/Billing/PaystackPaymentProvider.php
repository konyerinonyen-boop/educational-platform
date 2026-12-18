<?php

namespace App\Services\Billing;

use App\Exceptions\Subscription\PaymentVerificationException;
use App\Models\SubscriptionInvoice;
use Illuminate\Support\Facades\Http;

class PaystackPaymentProvider implements PaymentProvider
{
    public function name(): string
    {
        return 'paystack';
    }

    public function initialize(SubscriptionInvoice $invoice, string $email, string $callbackUrl): array
    {
        $response = Http::withToken((string) config('services.paystack.secret_key'))
            ->acceptJson()
            ->post(rtrim((string) config('services.paystack.base_url'), '/').'/transaction/initialize', [
                'email' => $email,
                'amount' => $invoice->amount,
                'currency' => $invoice->currency,
                'reference' => $invoice->number,
                'callback_url' => $callbackUrl,
                'metadata' => ['invoice_id' => $invoice->uuid, 'subscription_id' => $invoice->subscription->uuid],
            ])
            ->throw()
            ->json();

        if (! ($response['status'] ?? false) || ! isset($response['data']['reference'], $response['data']['authorization_url'])) {
            throw new PaymentVerificationException('The payment provider could not initialize checkout.');
        }

        return $response['data'];
    }

    public function verify(string $reference): array
    {
        $response = Http::withToken((string) config('services.paystack.secret_key'))
            ->acceptJson()
            ->get(rtrim((string) config('services.paystack.base_url'), '/').'/transaction/verify/'.rawurlencode($reference))
            ->throw()
            ->json();

        $data = $response['data'] ?? [];
        if (! ($response['status'] ?? false) || ! is_array($data)) {
            throw new PaymentVerificationException;
        }

        return [
            'successful' => ($data['status'] ?? null) === 'success',
            'reference' => (string) ($data['reference'] ?? $reference),
            'amount' => (int) ($data['amount'] ?? 0),
            'currency' => strtoupper((string) ($data['currency'] ?? '')),
            'provider_reference' => isset($data['id']) ? (string) $data['id'] : null,
            'paid_at' => $data['paid_at'] ?? null,
            'payload' => $data,
            'failure_reason' => $data['gateway_response'] ?? 'The provider did not confirm payment.',
        ];
    }

    public function validWebhookSignature(string $payload, ?string $signature): bool
    {
        $secret = (string) config('services.paystack.secret_key');

        return $secret !== '' && $signature !== null && hash_equals(hash_hmac('sha512', $payload, $secret), $signature);
    }

    public function webhookSignatureHeader(): string
    {
        return 'x-paystack-signature';
    }

    public function webhookEvent(array $payload): ?array
    {
        if (! isset($payload['event'], $payload['data']) || ! is_array($payload['data'])) {
            return null;
        }

        $data = $payload['data'];
        $reference = $data['reference'] ?? null;
        $id = $data['id'] ?? null;
        if (! is_string($reference) || $id === null) {
            return null;
        }

        return [
            'event_id' => (string) $id,
            'event_type' => (string) $payload['event'],
            'reference' => $reference,
        ];
    }
}
