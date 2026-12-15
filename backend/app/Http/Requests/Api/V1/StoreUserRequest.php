<?php

namespace App\Http\Requests\Api\V1;

use Illuminate\Foundation\Http\FormRequest;

class StoreUserRequest extends FormRequest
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
            'name' => ['required', 'string', 'max:100'],
            'code' => ['required', 'string', 'regex:/^\d{'.$min.','.$max.'}$/'],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            'code.regex' => 'Le code doit contenir entre '
                .config('poteau.code_min_length').' et '
                .config('poteau.code_max_length').' chiffres.',
        ];
    }
}
