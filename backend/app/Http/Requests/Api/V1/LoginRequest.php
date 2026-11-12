<?php

namespace App\Http\Requests\Api\V1;

use Illuminate\Foundation\Http\FormRequest;

class LoginRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    /**
     * @return array<string, array<int, string>>
     */
    public function rules(): array
    {
        return [
            'code' => ['required', 'string', 'min:4', 'max:8'],
            'device' => ['required', 'array'],
            'device.id' => ['required', 'uuid'],
            'device.name' => ['nullable', 'string', 'max:100'],
            'device.platform' => ['nullable', 'string', 'max:40'],
            'device.app_version' => ['nullable', 'string', 'max:40'],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            'code.required' => 'Saisissez votre code d\'accès.',
            'code.min' => 'Le code d\'accès est trop court.',
            'device.id.required' => 'Identifiant d\'appareil manquant.',
        ];
    }
}
