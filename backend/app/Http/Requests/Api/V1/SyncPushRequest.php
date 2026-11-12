<?php

namespace App\Http\Requests\Api\V1;

use Illuminate\Foundation\Http\FormRequest;

class SyncPushRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user() !== null;
    }

    /**
     * @return array<string, array<int, mixed>>
     */
    public function rules(): array
    {
        $maxOperations = (int) config('poteau.sync_max_operations');

        return [
            'schema_version' => ['required', 'integer', 'in:1'],
            'device_id' => ['required', 'uuid'],
            'batch_id' => ['nullable', 'uuid'],
            'bootstrap' => ['nullable', 'boolean'],
            'operations' => ['required', 'array', 'min:1', 'max:'.$maxOperations],
            'operations.*.op_id' => ['required', 'uuid'],
            'operations.*.action' => ['required', 'in:upsert,delete'],
            'operations.*.entity' => [
                'required',
                'in:settings,material,client,document,note,audit_entry,stock_movement',
            ],
            'operations.*.entity_id' => ['required', 'string', 'max:64'],
            'operations.*.client_updated_at' => ['nullable', 'date'],
            'operations.*.payload' => ['required', 'array'],
        ];
    }
}
