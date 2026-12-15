<?php

namespace App\Support;

use App\Models\AuditEntry;
use App\Models\Client;
use App\Models\CompanySettings;
use App\Models\Document;
use App\Models\DocumentContact;
use App\Models\DocumentLine;
use App\Models\LineReturn;
use App\Models\Material;
use App\Models\Note;
use App\Models\NumberRange;
use App\Models\Payment;
use App\Models\StockMovement;
use App\Models\User;

final class WireFormat
{
    /**
     * @return array<string, mixed>
     */
    public static function companySettings(CompanySettings $settings): array
    {
        return [
            'id' => $settings->id,
            'name' => $settings->name,
            'activities' => $settings->activities,
            'address' => $settings->address,
            'phone1' => $settings->phone1,
            'phone2' => $settings->phone2,
            'email' => $settings->email,
            'rccm' => $settings->rccm,
            'ifu' => $settings->ifu,
            'footer_text' => $settings->footer_text,
            'contract_text' => $settings->contract_text,
            'logo_base64' => $settings->logo_base64,
            'logo_file_name' => $settings->logo_file_name,
            'accent_color_value' => (int) $settings->accent_color_value,
            'owner_name' => $settings->owner_name,
            'employee_name' => $settings->employee_name,
            'client_updated_at' => DateCodec::timestamp($settings->client_updated_at),
            'server_revision' => $settings->server_revision !== null
                ? (int) $settings->server_revision
                : null,
        ];
    }

    /**
     * @return array<string, mixed>
     */
    public static function material(Material $material): array
    {
        return [
            'id' => $material->id,
            'name' => $material->name,
            'detail' => $material->detail,
            'total_quantity' => (int) $material->total_quantity,
            'is_active' => (bool) $material->is_active,
            'created_at' => DateCodec::timestamp($material->created_at),
            'client_updated_at' => DateCodec::timestamp($material->client_updated_at),
            'deleted_at' => DateCodec::timestamp($material->deleted_at),
            'server_revision' => $material->server_revision !== null
                ? (int) $material->server_revision
                : null,
        ];
    }

    /**
     * @return array<string, mixed>
     */
    public static function client(Client $client): array
    {
        return [
            'id' => $client->id,
            'type' => $client->type->value,
            'name' => $client->name,
            'ifu' => $client->ifu,
            'phone' => $client->phone,
            'whatsapp' => $client->whatsapp,
            'created_at' => DateCodec::timestamp($client->created_at),
            'client_updated_at' => DateCodec::timestamp($client->client_updated_at),
            'deleted_at' => DateCodec::timestamp($client->deleted_at),
            'server_revision' => $client->server_revision !== null
                ? (int) $client->server_revision
                : null,
        ];
    }

    /**
     * @return array<string, mixed>
     */
    public static function note(Note $note): array
    {
        return [
            'id' => $note->id,
            'text' => $note->text,
            'author' => $note->author_name,
            'author_role' => $note->author_role->value,
            'created_at' => DateCodec::timestamp($note->note_created_at),
            'client_updated_at' => DateCodec::timestamp($note->client_updated_at),
            'deleted_at' => DateCodec::timestamp($note->deleted_at),
            'server_revision' => $note->server_revision !== null
                ? (int) $note->server_revision
                : null,
        ];
    }

    /**
     * @return array<string, mixed>
     */
    public static function document(Document $document): array
    {
        $document->loadMissing(['lines.returns', 'contacts', 'payments']);

        return [
            'id' => $document->id,
            'type' => $document->type->value,
            'number' => $document->number,
            'number_value' => $document->number_value !== null
                ? (int) $document->number_value
                : null,
            'client_id' => $document->client_id,
            'client_name' => $document->client_name,
            'client_type' => $document->client_type?->value,
            'client_ifu' => $document->client_ifu,
            'client_phone' => $document->client_phone,
            'client_whatsapp' => $document->client_whatsapp,
            'site' => $document->site,
            'departure_date' => DateCodec::date($document->departure_date),
            'planned_return_date' => DateCodec::date($document->planned_return_date),
            'slab_date' => DateCodec::date($document->slab_date),
            'transport' => $document->transport,
            'contract_enabled' => (bool) $document->contract_enabled,
            'contract_text' => $document->contract_text,
            'other_info' => $document->other_info,
            'deposit' => (int) $document->deposit,
            'discount' => (int) $document->discount,
            'status' => $document->status->value,
            'valid_until' => DateCodec::date($document->valid_until),
            'origin_document_id' => $document->origin_document_id,
            'created_by' => $document->created_by,
            'created_at' => DateCodec::timestamp($document->document_created_at),
            'closed_at' => DateCodec::timestamp($document->closed_at),
            'is_deleted' => (bool) $document->is_deleted,
            'deleted_at' => DateCodec::timestamp($document->deleted_at),
            'stock_to_verify' => (bool) $document->stock_to_verify,
            'client_updated_at' => DateCodec::timestamp($document->client_updated_at),
            'server_revision' => $document->server_revision !== null
                ? (int) $document->server_revision
                : null,
            'lines' => $document->lines
                ->map(fn (DocumentLine $line): array => self::documentLine($line))
                ->values()
                ->all(),
            'contacts' => $document->contacts
                ->map(fn (DocumentContact $contact): array => [
                    'role' => $contact->role,
                    'name' => $contact->name,
                    'phone' => $contact->phone,
                ])
                ->values()
                ->all(),
            'payments' => $document->payments
                ->map(fn (Payment $payment): array => self::payment($payment))
                ->values()
                ->all(),
            'returns' => $document->returns
                ->map(fn (LineReturn $return): array => self::lineReturn($return))
                ->values()
                ->all(),
        ];
    }

    /**
     * @return array<string, mixed>
     */
    public static function documentLine(DocumentLine $line): array
    {
        return [
            'id' => $line->id,
            'material_id' => $line->material_id,
            'designation' => $line->designation,
            'detail' => $line->detail,
            'quantity' => (int) $line->quantity,
            'price_mode' => $line->price_mode->value,
            'unit_price' => (int) $line->unit_price,
            'days' => (int) $line->days,
            'period_label' => $line->period_label,
            'sold' => (bool) $line->sold,
            'amount' => (int) $line->amount,
            'returns' => $line->returns
                ->map(fn (LineReturn $return): array => self::lineReturn($return))
                ->values()
                ->all(),
        ];
    }

    /**
     * @return array<string, mixed>
     */
    public static function payment(Payment $payment): array
    {
        return [
            'id' => $payment->id,
            'amount' => (int) $payment->amount,
            'date' => DateCodec::date($payment->paid_on),
            'user_name' => $payment->user_name,
            'created_at' => DateCodec::timestamp($payment->client_created_at),
        ];
    }

    /**
     * @return array<string, mixed>
     */
    public static function lineReturn(LineReturn $return): array
    {
        return [
            'id' => $return->id,
            'line_id' => $return->document_line_id,
            'quantity' => (int) $return->quantity,
            'date' => DateCodec::date($return->returned_on),
            'user_name' => $return->user_name,
            'created_at' => DateCodec::timestamp($return->client_created_at),
        ];
    }

    /**
     * @return array<string, mixed>
     */
    public static function auditEntry(AuditEntry $entry): array
    {
        return [
            'id' => $entry->id,
            'document_id' => $entry->document_id,
            'at' => DateCodec::timestamp($entry->occurred_at),
            'user_name' => $entry->user_name,
            'field' => $entry->field,
            'old_value' => $entry->old_value,
            'new_value' => $entry->new_value,
        ];
    }

    /**
     * @return array<string, mixed>
     */
    public static function stockMovement(StockMovement $movement): array
    {
        return [
            'id' => $movement->id,
            'material_id' => $movement->material_id,
            'type' => $movement->type->value,
            'quantity' => (int) $movement->quantity,
            'document_id' => $movement->document_id,
            'document_number' => $movement->document_number,
            'date' => DateCodec::timestamp($movement->occurred_at),
            'user_name' => $movement->user_name,
        ];
    }

    /**
     * @return array<string, mixed>
     */
    public static function userCodes(User $user): array
    {
        return [
            'id' => $user->id,
            'role' => $user->role->value,
            'name' => $user->name,
            'is_active' => (bool) $user->is_active,
            'code_version' => (int) $user->code_version,
            'offline_salt' => $user->offline_salt,
            'offline_hash' => $user->offline_hash,
            'must_change_code' => (bool) $user->must_change_code,
            'updated_at' => DateCodec::timestamp($user->updated_at),
            'server_revision' => $user->server_revision !== null
                ? (int) $user->server_revision
                : null,
        ];
    }

    /**
     * @return array<string, mixed>
     */
    public static function userSummary(User $user): array
    {
        return [
            'id' => $user->id,
            'name' => $user->name,
            'role' => $user->role->value,
            'is_active' => (bool) $user->is_active,
            'must_change_code' => (bool) $user->must_change_code,
            'code_version' => (int) $user->code_version,
            'last_login_at' => DateCodec::timestamp($user->last_login_at),
            'created_at' => DateCodec::timestamp($user->created_at),
        ];
    }

    /**
     * @return array<string, mixed>
     */
    public static function numberRange(NumberRange $range): array
    {
        return [
            'id' => $range->id,
            'document_type' => $range->document_type->value,
            'prefix' => $range->prefix,
            'start' => (int) $range->start_number,
            'end' => (int) $range->end_number,
            'status' => $range->status,
        ];
    }
}
