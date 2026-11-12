<?php

namespace App\Models;

use App\Enums\PriceMode;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

#[Fillable([
    'id',
    'document_id',
    'material_id',
    'designation',
    'detail',
    'quantity',
    'price_mode',
    'unit_price',
    'days',
    'period_label',
    'sold',
    'amount',
    'position',
])]
class DocumentLine extends Model
{
    use HasUuids;

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'price_mode' => PriceMode::class,
            'quantity' => 'integer',
            'unit_price' => 'integer',
            'days' => 'integer',
            'sold' => 'boolean',
            'amount' => 'integer',
            'position' => 'integer',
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
     * @return HasMany<LineReturn, $this>
     */
    public function returns(): HasMany
    {
        return $this->hasMany(LineReturn::class, 'document_line_id');
    }

    public function returnedQuantity(): int
    {
        return (int) $this->returns->sum('quantity');
    }

    public function remainingQuantity(): int
    {
        if ($this->sold || $this->material_id === null) {
            return 0;
        }

        return max(0, $this->quantity - $this->returnedQuantity());
    }

    public function isPrestation(): bool
    {
        return $this->material_id === null;
    }

    public function computeAmount(): int
    {
        return $this->price_mode->amount(
            $this->quantity,
            $this->unit_price,
            $this->days,
        );
    }
}
