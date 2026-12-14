<?php
namespace App\Http\Requests\Api\V1;
use Illuminate\Foundation\Http\FormRequest; use Illuminate\Validation\Rule;
class ReviewTutorialMembershipRequest extends FormRequest { public function authorize(): bool { return $this->user()!==null; } public function rules(): array { return ['status'=>['required','string',Rule::in(['active','rejected'])]]; } }
