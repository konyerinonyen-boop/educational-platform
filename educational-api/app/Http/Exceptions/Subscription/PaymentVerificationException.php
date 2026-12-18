<?php

namespace App\Exceptions\Subscription;

class PaymentVerificationException extends SubscriptionException
{
    public function __construct(string $message = 'The payment could not be verified.')
    {
        parent::__construct($message, 422);
    }
}
