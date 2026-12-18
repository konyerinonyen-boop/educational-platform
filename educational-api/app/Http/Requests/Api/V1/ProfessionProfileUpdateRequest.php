<?php

namespace App\Http\Requests\Api\V1;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class ProfessionProfileUpdateRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'primary_profession_id' => ['sometimes', 'nullable', 'integer', Rule::exists('professions', 'id')->where('is_active', true)],
            'profession_ids' => ['sometimes', 'array', 'max:20'],
            'profession_ids.*' => ['integer', Rule::exists('professions', 'id')->where('is_active', true)],
            'headline' => ['sometimes', 'nullable', 'string', 'max:180'],
            'bio' => ['sometimes', 'nullable', 'string', 'max:5000'],
            'years_experience' => ['sometimes', 'nullable', 'integer', 'min:0', 'max:80'],
            'skills' => ['sometimes', 'nullable', 'array', 'max:30'],
            'skills.*' => ['string', 'max:100'],
            'employment_type' => ['sometimes', 'nullable', Rule::in(['full_time', 'part_time', 'contract', 'internship', 'temporary'])],
            'preferred_location' => ['sometimes', 'nullable', 'string', 'max:180'],
            'availability' => ['sometimes', Rule::in(['available', 'currently_employed', 'open_to_opportunities', 'not_available'])],
            'is_job_seeking' => ['sometimes', 'boolean'],
            'portfolio_url' => ['sometimes', 'nullable', 'url', 'max:255'],
            'linkedin_url' => ['sometimes', 'nullable', 'url', 'max:255'],
            'cv' => ['sometimes', 'file', 'mimes:pdf,doc,docx', 'max:5120'],
            'profile_photo' => ['sometimes', 'image', 'mimes:jpg,jpeg,png,webp', 'max:5120'],
            'qualifications' => ['sometimes', 'array', 'max:20'],
            'qualifications.*.qualification' => ['required', 'string', 'max:180'],
            'qualifications.*.institution' => ['nullable', 'string', 'max:180'],
            'qualifications.*.year_completed' => ['nullable', 'integer', 'min:1950', 'max:'.now()->year],
            'work_experiences' => ['sometimes', 'array', 'max:20'],
            'work_experiences.*.job_title' => ['required', 'string', 'max:180'],
            'work_experiences.*.organization' => ['nullable', 'string', 'max:180'],
            'work_experiences.*.description' => ['nullable', 'string', 'max:5000'],
            'work_experiences.*.started_on' => ['nullable', 'date'],
            'work_experiences.*.ended_on' => ['nullable', 'date'],
            'work_experiences.*.is_current' => ['sometimes', 'boolean'],
        ];
    }
}
