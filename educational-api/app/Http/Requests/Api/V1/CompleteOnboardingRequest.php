<?php

namespace App\Http\Requests\Api\V1;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class CompleteOnboardingRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'account_type' => ['required', 'string', Rule::in(['student', 'teacher', 'tutorial_owner'])],
            'date_of_birth' => ['nullable', 'date'],
            'school_name' => ['nullable', 'string', 'max:180'],
            'education_level' => ['nullable', 'string', 'max:100'],
            'bio' => ['nullable', 'string', 'max:5000'],
            'qualification' => ['nullable', 'string', 'max:180'],
            'years_experience' => ['nullable', 'integer', 'min:0', 'max:80'],
            'subjects' => ['nullable', 'array'],
            'subjects.*' => ['string', 'max:100'],
            'tutorial_name' => ['required_if:account_type,tutorial_owner', 'nullable', 'string', 'max:180'],
        ];
    }

    protected function prepareForValidation(): void
    {
        if (is_string($this->input('tutorial_name'))) {
            $this->merge(['tutorial_name' => trim($this->input('tutorial_name'))]);
        }
    }
}
