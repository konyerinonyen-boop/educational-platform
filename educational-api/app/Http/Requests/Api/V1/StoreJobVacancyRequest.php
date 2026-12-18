<?php

namespace App\Http\Requests\Api\V1;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class StoreJobVacancyRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        $required = $this->isMethod('post') ? 'required' : 'sometimes';

        return [
            'profession_id' => ['nullable', 'integer', Rule::exists('professions', 'id')->where('is_active', true)],
            'title' => [$required, 'string', 'max:180'],
            'description' => [$required, 'string', 'max:10000'],
            'required_qualifications' => ['sometimes', 'array', 'max:30'],
            'required_qualifications.*' => ['string', 'max:180'],
            'responsibilities' => ['nullable', 'string', 'max:10000'],
            'experience_years' => ['nullable', 'integer', 'min:0', 'max:80'],
            'salary_min' => ['nullable', 'integer', 'min:0'],
            'salary_max' => ['nullable', 'integer', 'min:0', 'gte:salary_min'],
            'currency' => ['sometimes', 'string', 'size:3'],
            'employment_type' => [$required, Rule::in(['full_time', 'part_time', 'contract', 'internship', 'temporary'])],
            'location' => ['nullable', 'string', 'max:180'],
            'work_arrangement' => ['sometimes', Rule::in(['onsite', 'hybrid', 'remote'])],
            'application_deadline' => ['nullable', 'date', 'after:now'],
            'status' => ['sometimes', Rule::in(['draft', 'published', 'paused', 'closed'])],
        ];
    }
}
