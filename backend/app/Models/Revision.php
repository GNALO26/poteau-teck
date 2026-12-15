<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use MongoDB\Laravel\Eloquent\Model;

#[Fillable(['revision', 'entity_type', 'entity_id', 'operation_id', 'change_kind', 'changed_at'])]
class Revision extends Model
{
    public $timestamps = false;

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'revision' => 'integer',
            'changed_at' => 'datetime',
        ];
    }
}
