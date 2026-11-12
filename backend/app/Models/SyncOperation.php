<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;

#[Fillable([
    'op_id',
    'device_id',
    'user_id',
    'entity_type',
    'entity_id',
    'action',
    'client_updated_at',
    'payload_hash',
    'status',
    'result_revision',
    'error_code',
    'result_json',
    'received_at',
    'applied_at',
])]
class SyncOperation extends Model
{
    protected $primaryKey = 'op_id';

    public $incrementing = false;

    public $timestamps = false;

    protected $keyType = 'string';

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'client_updated_at' => 'datetime',
            'result_json' => 'array',
            'result_revision' => 'integer',
            'received_at' => 'datetime',
            'applied_at' => 'datetime',
        ];
    }
}
