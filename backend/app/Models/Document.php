<?php

namespace App\Models;

use App\Enums\ClientType;
use App\Enums\DocumentStatus;
use App\Enums\DocumentType;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

#[Fillable([
    'id',
    'city_id',
    'type',
    'number',
    'number_value',
    'number_range_id',
    'client_id',
    'client_name',
    'client_type',
    'client_ifu',
    'client_phone',
    'client_whatsapp',
    'site',
    'departure_date',
    'planned_return_date',
    'slab_date',
    'transport',
    'contract_enabled',
    'contract_text',
    'other_info',
    'deposit',
    'discount',
    'status',
    'valid_until',
    'origin_document_id',
    'created_by',
    'created_by_user_id',
    'document_created_at',
    'closed_at',
    'is_deleted',
    'deleted_at',
    'stock_to_verify',
    'stock_verified_at',
    'stock_verified_by',
    'client_updated_at',
    'origin_device_id',
    'server_revision',
])]
class Document extends Model
{
    use HasUuids;

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'type' => DocumentType::class,
            'status' => DocumentStatus::class,
            'client_type' => ClientType::class,
            'departure_date' => 'date',
            'planned_return_date' => 'date',
            'slab_date' => 'date',
            'valid_until' => 'date',
            'number_value' => 'integer',
            'deposit' => 'integer',
            'discount' => 'integer',
            'contract_enabled' => 'boolean',
            'is_deleted' => 'boolean',
            'stock_to_verify' => 'boolean',
            'document_created_at' => 'datetime',
            'closed_at' => 'datetime',
            'deleted_at' => 'datetime',
            'stock_verified_at' => 'datetime',
            'client_updated_at' => 'datetime',
            'server_revision' => 'integer',
        ];
    }

    /**
     * @return HasMany<DocumentLine, $this>
     */
    public function lines(): HasMany
    {
        return $this->hasMany(DocumentLine::class)->orderBy('position');
    }

    /**
     * @return HasMany<DocumentContact, $this>
     */
    public function contacts(): HasMany
    {
        return $this->hasMany(DocumentContact::class)->orderBy('position');
    }

    /**
     * @return HasMany<Payment, $this>
     */
    public function payments(): HasMany
    {
        return $this->hasMany(Payment::class)->orderBy('paid_on');
    }

    /**
     * @return HasMany<LineReturn, $this>
     */
    public function returns(): HasMany
    {
        return $this->hasMany(LineReturn::class)->orderBy('returned_on');
    }

    /**
     * @return BelongsTo<Client, $this>
     */
    public function client(): BelongsTo
    {
        return $this->belongsTo(Client::class, 'client_id');
    }

    public function isInvoice(): bool
    {
        return $this->type === DocumentType::Invoice;
    }

    public function isQuote(): bool
    {
        return $this->type === DocumentType::Quote;
    }

    public function isOpen(): bool
    {
        return $this->status === DocumentStatus::Open;
    }

    public function isClosed(): bool
    {
        return $this->status === DocumentStatus::Closed;
    }

    public function isDeleted(): bool
    {
        return $this->is_deleted;
    }

    public function totalAmount(): int
    {
        return (int) $this->lines->sum('amount');
    }

    public function payableAmount(): int
    {
        return max(0, $this->totalAmount() - (int) $this->discount);
    }

    public function paidAmount(): int
    {
        return (int) $this->payments->sum('amount');
    }

    public function balanceDue(): int
    {
        return $this->payableAmount() - $this->paidAmount();
    }

    public function hasUnreturned(): bool
    {
        return $this->lines->contains(
            fn (DocumentLine $line): bool => ! $line->sold
                && $line->material_id !== null
                && $line->remainingQuantity() > 0
        );
    }

    public function allReturned(): bool
    {
        return ! $this->hasUnreturned();
    }

    public function canClose(): bool
    {
        return $this->isOpen()
            && $this->allReturned()
            && $this->balanceDue() <= 0;
    }
}
