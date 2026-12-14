<?php
namespace App\Http\Requests\Api\V1;
use Illuminate\Foundation\Http\FormRequest; use Illuminate\Validation\Rule;
class StoreTutorialRequest extends FormRequest { public function authorize(): bool { return $this->user()!==null; } public function rules(): array { return ['name'=>['required','string','min:2','max:160'],'description'=>['nullable','string','max:5000'],'contact_email'=>['nullable','email','max:255'],'contact_phone'=>['nullable','string','max:30'],'address'=>['nullable','string','max:500'],'joining_policy'=>['sometimes','string',Rule::in(['approval','automatic'])]]; } }
