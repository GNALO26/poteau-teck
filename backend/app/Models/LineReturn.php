<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable([
    'id',
    'document_id',
    'document_line_id',
    'quantity',
    'returned_on',
    'user_name',
    'user_id',
    'origin_device_id',
    'client_created_at',
])]
class LineReturn extends Model
{
    use HasUuids;

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'quantity' => 'integer',
            'returned_on' => 'date',
            'client_created_at' => 'datetime',
        ];
    }

    /**
     * @return BelongsTo<Document, $this>
     */
    public function document(): BelongsTo
    {
        return $this->belongsTo(Document::class);
    }

    /**
     * @return BelongsTo<DocumentLine, $this>
     */
    public function line(): BelongsTo
    {
        return $this->belongsTo(DocumentLine::class, 'document_line_id');
    }
}
