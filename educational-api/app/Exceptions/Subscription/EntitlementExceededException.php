<?php

namespace App\Exceptions\Subscription;

use Illuminate\Http\JsonResponse;

class EntitlementExceededException extends SubscriptionException
{
    /** @param array{feature: string, used: int, limit: int|null, remaining: int|null, current_plan: array{id: int, name: string, slug: string}|null, recommended_plan: array{id: int, name: string, slug: string}|null, message: string} $details */
    public function __construct(private readonly array $details)
    {
        parent::__construct($details['message'], 403);
    }

    public function render(): JsonResponse
    {
        return response()->json([
            'success' => false,
            'message' => $this->getMessage(),
            'data' => ['entitlement' => $this->details],
        ], 403);
    }
}
