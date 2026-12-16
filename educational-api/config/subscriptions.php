<?php

return [
    'default_provider' => env('SUBSCRIPTION_PAYMENT_PROVIDER', 'paystack'),
    'callback_url' => env('SUBSCRIPTION_PAYMENT_CALLBACK_URL'),
    'webhook_tolerance_seconds' => 300,
];
