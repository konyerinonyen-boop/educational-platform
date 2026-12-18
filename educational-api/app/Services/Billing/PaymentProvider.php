<?php

namespace App\Services\Billing;

use App\Models\SubscriptionInvoice;

interface PaymentProvider
{
    public function name(): string;

    /** @return array{reference: string, authorization_url: string, access_code?: string} */
    public function initialize(SubscriptionInvoice $invoice, string $email, string $callbackUrl): array;

    /** @return array{successful: bool, reference: string, amount: int, currency: string, provider_reference?: string, paid_at?: string, payload: array<string, mixed>, failure_reason?: string} */
    public function verify(string $reference): array;

    /** @param array<string, mixed> $payload */
    public function validWebhookSignature(string $payload, ?string $signature): bool;

    public function webhookSignatureHeader(): string;

    /** @return array{event_id: string, event_type: string, reference: string}|null */
    public function webhookEvent(array $payload): ?array;
}
