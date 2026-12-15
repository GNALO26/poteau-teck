<?php

namespace App\Http\Requests\Api\V1;

use Illuminate\Foundation\Http\FormRequest;

class UpdateCodesRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->isOwner() === true;
    }

    /**
     * @return array<string, array<int, string>>
     */
    public function rules(): array
    {
        $min = (int) config('poteau.code_min_length');
        $max = (int) config('poteau.code_max_length');

        return [
            'current_code' => ['required', 'string', 'min:4', 'max:8'],
            'target_role' => ['nullable', 'required_without:target_user_id', 'string', 'in:owner,employee'],
            'target_user_id' => ['nullable', 'required_without:target_role', 'uuid'],
            'new_code' => ['required', 'string', 'regex:/^\d{'.$min.','.$max.'}$/'],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            'current_code.required' => 'Saisissez votre code actuel.',
            'new_code.regex' => 'Le nouveau code doit contenir entre '
                .config('poteau.code_min_length').' et '
                .config('poteau.code_max_length').' chiffres.',
        ];
    }
}
