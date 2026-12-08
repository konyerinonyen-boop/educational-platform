<?php

namespace App\Http\Requests\Api\V1;

use Illuminate\Contracts\Validation\ValidationRule;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class CreateTutorialInvitationRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user() !== null;
    }

    /**
     * @return array<string, ValidationRule|array<mixed>|string>
     */
    public function rules(): array
    {
        return [
            'role' => ['required', 'string', Rule::in(['student', 'teacher', 'staff'])],
            'expires_in_days' => ['sometimes', 'integer', 'min:1', 'max:90'],
            'max_uses' => ['sometimes', 'integer', 'min:1', 'max:500'],
        ];
    }
}
