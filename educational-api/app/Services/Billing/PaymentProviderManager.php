<?php

namespace App\Services\Billing;

use InvalidArgumentException;

class PaymentProviderManager
{
    /** @param iterable<string, PaymentProvider> $providers */
    public function __construct(private readonly iterable $providers) {}

    public function provider(?string $name = null): PaymentProvider
    {
        $name = $name ?? config('services.subscriptions.default_provider', 'paystack');
        foreach ($this->providers as $provider) {
            if ($provider->name() === $name) {
                return $provider;
            }
        }

        throw new InvalidArgumentException('The requested payment provider is not configured.');
    }
}
