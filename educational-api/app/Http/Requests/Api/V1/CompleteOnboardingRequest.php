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
            'account_type' => ['required', 'string', Rule::in(['student', 'profession', 'tutorial_owner'])],
            'date_of_birth' => ['nullable', 'date'],
            'school_name' => ['nullable', 'string', 'max:180'],
            'education_level' => ['nullable', 'string', 'max:100'],
            'bio' => ['nullable', 'string', 'max:5000'],
            'qualification' => ['nullable', 'string', 'max:180'],
            'years_experience' => ['nullable', 'integer', 'min:0', 'max:80'],
            'subjects' => ['nullable', 'array'],
            'subjects.*' => ['string', 'max:100'],
            'headline' => ['nullable', 'string', 'max:180'],
            'primary_profession_id' => ['nullable', 'integer', Rule::exists('professions', 'id')->where('is_active', true)],
            'skills' => ['nullable', 'array', 'max:30'],
            'skills.*' => ['string', 'max:100'],
            'employment_type' => ['nullable', Rule::in(['full_time', 'part_time', 'contract', 'internship', 'temporary'])],
            'preferred_location' => ['nullable', 'string', 'max:180'],
            'availability' => ['sometimes', Rule::in(['available', 'currently_employed', 'open_to_opportunities', 'not_available'])],
            'is_job_seeking' => ['sometimes', 'boolean'],
            'portfolio_url' => ['nullable', 'url', 'max:255'],
            'linkedin_url' => ['nullable', 'url', 'max:255'],
            'tutorial_name' => ['required_if:account_type,tutorial_owner', 'nullable', 'string', 'max:180'],
        ];
    }

    protected function prepareForValidation(): void
    {
        if ($this->input('account_type') === 'teacher') {
            $this->merge(['account_type' => 'profession']);
        }

        if (is_string($this->input('tutorial_name'))) {
            $this->merge(['tutorial_name' => trim($this->input('tutorial_name'))]);
        }
    }
}
