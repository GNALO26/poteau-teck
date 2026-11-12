<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;

#[Fillable(['document_type', 'prefix', 'last_allocated'])]
class NumberSequence extends Model
{
    protected $primaryKey = 'document_type';

    public $incrementing = false;

    protected $keyType = 'string';

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'last_allocated' => 'integer',
        ];
    }
}
