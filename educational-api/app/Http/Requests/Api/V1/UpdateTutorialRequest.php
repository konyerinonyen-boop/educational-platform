<?php
namespace App\Http\Requests\Api\V1;
use Illuminate\Foundation\Http\FormRequest; use Illuminate\Validation\Rule;
class UpdateTutorialRequest extends FormRequest { public function authorize(): bool { return $this->user()!==null; } public function rules(): array { return ['name'=>['sometimes','required','string','min:2','max:160'],'description'=>['sometimes','nullable','string','max:5000'],'contact_email'=>['sometimes','nullable','email','max:255'],'contact_phone'=>['sometimes','nullable','string','max:30'],'address'=>['sometimes','nullable','string','max:500'],'joining_policy'=>['sometimes','string',Rule::in(['approval','automatic'])]]; } }
