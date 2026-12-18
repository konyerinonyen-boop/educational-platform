<?php

namespace App\Http\Requests\Api\V1;

use Illuminate\Contracts\Validation\ValidationRule;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class RegisterRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    /**
     * @return array<string, ValidationRule|array<mixed>|string>
     */
    public function rules(): array
    {
        return [
            'first_name' => ['required', 'string', 'max:125'],
            'last_name' => ['required', 'string', 'max:125'],
            'email' => ['required', 'string', 'email', 'max:255', Rule::unique('users', 'email')],
            'phone' => ['sometimes', 'nullable', 'string', 'max:255', Rule::unique('users', 'phone')],
            'password' => ['required', 'string', 'confirmed', 'min:8', 'max:255'],
            'account_type' => ['sometimes', 'string', Rule::in(['student', 'profession', 'tutorial_owner'])],
            'tutorial_name' => ['required_if:account_type,tutorial_owner', 'nullable', 'string', 'max:180'],
            'date_of_birth' => ['sometimes', 'nullable', 'date'],
            'school_name' => ['sometimes', 'nullable', 'string', 'max:180'],
            'education_level' => ['sometimes', 'nullable', 'string', 'max:100'],
            'bio' => ['sometimes', 'nullable', 'string', 'max:5000'],
            'qualification' => ['sometimes', 'nullable', 'string', 'max:180'],
            'years_experience' => ['sometimes', 'nullable', 'integer', 'min:0', 'max:80'],
            'subjects' => ['sometimes', 'nullable', 'array'],
            'subjects.*' => ['string', 'max:100'],
            'headline' => ['sometimes', 'nullable', 'string', 'max:180'],
            'primary_profession_id' => ['sometimes', 'nullable', 'integer', Rule::exists('professions', 'id')->where('is_active', true)],
            'skills' => ['sometimes', 'nullable', 'array', 'max:30'],
            'skills.*' => ['string', 'max:100'],
            'employment_type' => ['sometimes', 'nullable', Rule::in(['full_time', 'part_time', 'contract', 'internship', 'temporary'])],
            'preferred_location' => ['sometimes', 'nullable', 'string', 'max:180'],
            'availability' => ['sometimes', Rule::in(['available', 'currently_employed', 'open_to_opportunities', 'not_available'])],
            'is_job_seeking' => ['sometimes', 'boolean'],
            'portfolio_url' => ['sometimes', 'nullable', 'url', 'max:255'],
            'linkedin_url' => ['sometimes', 'nullable', 'url', 'max:255'],
        ];
    }

    protected function prepareForValidation(): void
    {
        if ($this->input('account_type') === 'teacher') {
            $this->merge(['account_type' => 'profession']);
        }

        $this->merge([
            'account_type' => $this->input('account_type', 'student'),
        ]);

        if (is_string($this->input('email'))) {
            $this->merge(['email' => mb_strtolower(trim($this->input('email')))]);
        }

        if (is_string($this->input('phone'))) {
            $this->merge(['phone' => trim($this->input('phone'))]);
        }

        if (is_string($this->input('tutorial_name'))) {
            $this->merge(['tutorial_name' => trim($this->input('tutorial_name'))]);
        }
    }
}
