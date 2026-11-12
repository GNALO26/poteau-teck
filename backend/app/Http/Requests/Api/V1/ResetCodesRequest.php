<?php

namespace App\Http\Requests\Api\V1;

use Illuminate\Foundation\Http\FormRequest;

class ResetCodesRequest extends FormRequest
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
        return [
            'current_code' => ['required', 'string', 'min:4', 'max:8'],
            'target_role' => ['required', 'string', 'in:owner,employee,all'],
        ];
    }
}
