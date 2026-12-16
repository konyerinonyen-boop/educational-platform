<?php

namespace App\Http\Requests\Api\V1;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class AdminSubscriptionGrantRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->hasRole('super_admin') === true || $this->user()?->hasPermissionTo('manage subscriptions') === true;
    }

    public function rules(): array
    {
        return [
            'plan_id' => ['required', 'integer', 'exists:subscription_plans,id'],
            'billing_cycle' => ['required', Rule::in(['monthly', 'annual'])],
            'custom_entitlements' => ['nullable', 'array'],
            'custom_entitlements.*.type' => ['required', Rule::in(['boolean', 'limit'])],
            'custom_entitlements.*.enabled' => ['required', 'boolean'],
            'custom_entitlements.*.limit' => ['nullable', 'integer', 'min:0'],
            'reason' => ['required', 'string', 'max:1000'],
        ];
    }
}
