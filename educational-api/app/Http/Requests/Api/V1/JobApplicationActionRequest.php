<?php

namespace App\Http\Requests\Api\V1;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class JobApplicationActionRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'action' => ['required', Rule::in(['shortlist', 'reject', 'interview', 'offer', 'hire'])],
            'review_notes' => ['nullable', 'string', 'max:5000'],
            'scheduled_at' => ['required_if:action,interview', 'nullable', 'date', 'after:now'],
            'interview_mode' => ['required_if:action,interview', Rule::in(['onsite', 'online', 'phone'])],
            'location' => ['nullable', 'string', 'max:500'],
            'interview_notes' => ['nullable', 'string', 'max:5000'],
            'offer_salary' => ['required_if:action,offer', 'nullable', 'integer', 'min:0'],
            'offer_expires_at' => ['nullable', 'date', 'after:now'],
            'employment_role' => ['required_if:action,hire', 'nullable', 'string', 'max:120'],
        ];
    }
}
