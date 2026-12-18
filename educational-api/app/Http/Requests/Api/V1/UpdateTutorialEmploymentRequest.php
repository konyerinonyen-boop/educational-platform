<?php

namespace App\Http\Requests\Api\V1;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class UpdateTutorialEmploymentRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'role' => ['sometimes', 'string', 'max:120'],
            'permissions' => ['sometimes', 'array', 'max:30'],
            'permissions.*' => [Rule::in(['manage_recruitment', 'manage_employees', 'view_applications'])],
            'status' => ['sometimes', Rule::in(['active', 'suspended', 'ended'])],
        ];
    }
}
