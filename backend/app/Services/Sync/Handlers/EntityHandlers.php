<?php

namespace App\Services\Sync\Handlers;

use App\Enums\RevisionChangeKind;
use App\Enums\SyncConflictType;
use App\Enums\SyncOperationStatus;
use App\Models\AuditEntry;
use App\Models\Client;
use App\Models\CompanySettings;
use App\Models\Device;
use App\Models\Document;
use App\Models\Material;
use App\Models\Note;
use App\Models\StockMovement;
use App\Models\User;
use App\Services\StockService;
use App\Services\Sync\ConflictService;
use App\Services\Sync\LwwResolver;
use App\Services\Sync\RevisionService;
use App\Services\Sync\SyncException;
use App\Services\Sync\SyncResult;
use App\Support\DateCodec;
use App\Support\WireFormat;
use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\Validator;

final class EntityHandlers
{
    public function __construct(
        private readonly RevisionService $revisions,
        private readonly LwwResolver $lww,
        private readonly ConflictService $conflicts,
        private readonly StockService $stock,
    ) {
    }

    /**
     * @param  array<string, mixed>  $operation
     */
    public function handle(
        string $entity,
        array $operation,
        User $user,
        Device $device,
    ): SyncResult {
        return match ($entity) {
            'settings' => $this->settings($operation, $user, $device),
            'material' => $this->material($operation, $user, $device),
            'client' => $this->client($operation, $user, $device),
            'note' => $this->note($operation, $user, $device),
            'audit_entry' => $this->auditEntry($operation, $user, $device),
            'stock_movement' => $this->stockMovement($operation, $user, $device),
            default => throw new SyncException(
                'UNKNOWN_ENTITY',
                'Type d\'entité inconnu : '.$entity.'.',
            ),
        };
    }

    /**
     * @param  array<string, mixed>  $operation
     */
    private function settings(array $operation, User $user, Device $device): SyncResult
    {
        $this->assertOwner($user);

        if (($operation['action'] ?? 'upsert') !== 'upsert') {
            throw new SyncException('SETTINGS_DELETE_FORBIDDEN', 'Les paramètres ne peuvent pas être supprimés.');
        }

        $payload = (array) $operation['payload'];
        $validator = Validator::make($payload, [
            'name' => ['required', 'string', 'max:255'],
            'activities' => ['nullable', 'string'],
            'address' => ['nullable', 'string'],
            'phone1' => ['nullable', 'string', 'max:50'],
            'phone2' => ['nullable', 'string', 'max:50'],
            'email' => ['nullable', 'email'],
            'rccm' => ['nullable', 'string', 'max:100'],
            'ifu' => ['nullable', 'string', 'max:100'],
            'footer_text' => ['nullable', 'string'],
            'contract_text' => ['nullable', 'string'],
            'logo_base64' => ['nullable', 'string'],
            'logo_file_name' => ['nullable', 'string', 'max:255'],
            'accent_color_value' => ['nullable', 'integer'],
            'owner_name' => ['nullable', 'string', 'max:100'],
            'employee_name' => ['nullable', 'string', 'max:100'],
        ]);

        if ($validator->fails()) {
            throw new SyncException('VALIDATION', (string) $validator->errors()->first());
        }

        if (isset($payload['logo_base64']) && $payload['logo_base64'] !== null) {
            $decoded = base64_decode((string) $payload['logo_base64'], true);

            if ($decoded === false || strlen($decoded) > 1_500_000) {
                throw new SyncException('LOGO_INVALID', 'Le logo est invalide ou dépasse 1,5 Mo.');
            }
        }

        $settings = CompanySettings::current();
        [$incoming, $clockSkew] = $this->lww->parseIncoming(
            $operation['client_updated_at'] ?? null
        );

        if ($clockSkew && $incoming !== null) {
            $this->conflicts->record(
                SyncConflictType::ClockSkew,
                ['incoming' => $operation['client_updated_at'] ?? null],
                'settings',
                '1',
            );
        }

        $incoming ??= CarbonImmutable::now();

        if (! $this->lww->incomingWins(
            $incoming,
            $device->id,
            $settings->client_updated_at,
            $settings->origin_device_id,
        )) {
            return SyncResult::conflict(
                (int) ($settings->server_revision ?? 0),
                WireFormat::companySettings($settings),
                'Une version plus récente des paramètres existe sur le serveur.',
                'STALE_WRITE',
            );
        }

        $settings->fill([
            'name' => $payload['name'],
            'activities' => $payload['activities'] ?? null,
            'address' => $payload['address'] ?? null,
            'phone1' => $payload['phone1'] ?? null,
            'phone2' => $payload['phone2'] ?? null,
            'email' => $payload['email'] ?? null,
            'rccm' => $payload['rccm'] ?? null,
            'ifu' => $payload['ifu'] ?? null,
            'footer_text' => $payload['footer_text'] ?? null,
            'contract_text' => $payload['contract_text'] ?? null,
            'logo_base64' => array_key_exists('logo_base64', $payload)
                ? $payload['logo_base64']
                : $settings->logo_base64,
            'logo_file_name' => array_key_exists('logo_file_name', $payload)
                ? $payload['logo_file_name']
                : $settings->logo_file_name,
            'accent_color_value' => $payload['accent_color_value'] ?? $settings->accent_color_value,
            'owner_name' => $payload['owner_name'] ?? null,
            'employee_name' => $payload['employee_name'] ?? null,
            'client_updated_at' => $incoming,
            'origin_device_id' => $device->id,
        ]);

        $settings->save();

        $revision = $this->revisions->next(
            'settings',
            '1',
            (string) ($operation['op_id'] ?? ''),
            RevisionChangeKind::Upsert,
        );

        $settings->forceFill(['server_revision' => $revision])->save();

        return SyncResult::applied($revision, WireFormat::companySettings($settings));
    }

    /**
     * @param  array<string, mixed>  $operation
     */
    private function material(array $operation, User $user, Device $device): SyncResult
    {
        $this->assertOwner($user);

        $payload = (array) $operation['payload'];
        $materialId = (string) $operation['entity_id'];
        $existing = Material::query()->find($materialId);
        [$incoming, $clockSkew] = $this->lww->parseIncoming(
            $operation['client_updated_at'] ?? null
        );

        if ($clockSkew && $incoming !== null) {
            $this->conflicts->record(
                SyncConflictType::ClockSkew,
                ['incoming' => $operation['client_updated_at'] ?? null],
                'material',
                $materialId,
            );
        }

        if (($operation['action'] ?? 'upsert') === 'delete') {
            if ($existing === null) {
                throw new SyncException('MATERIAL_NOT_FOUND', 'Matériel introuvable.');
            }

            $incoming ??= CarbonImmutable::now();

            if (! $this->lww->incomingWins(
                $incoming,
                $device->id,
                $existing->client_updated_at,
                $existing->origin_device_id,
            )) {
                return SyncResult::conflict(
                    (int) ($existing->server_revision ?? 0),
                    WireFormat::material($existing),
                    'Une version plus récente existe sur le serveur.',
                    'STALE_WRITE',
                );
            }

            $existing->forceFill([
                'deleted_at' => CarbonImmutable::now(),
                'client_updated_at' => $incoming,
                'origin_device_id' => $device->id,
            ])->save();

            $revision = $this->revisions->next(
                'material',
                $existing->id,
                (string) ($operation['op_id'] ?? ''),
                RevisionChangeKind::Delete,
            );

            $existing->forceFill(['server_revision' => $revision])->save();

            return SyncResult::applied($revision, WireFormat::material($existing));
        }

        $validator = Validator::make($payload, [
            'name' => ['required', 'string', 'max:255'],
            'detail' => ['nullable', 'string'],
            'total_quantity' => ['required', 'integer', 'min:0'],
            'is_active' => ['nullable', 'boolean'],
        ]);

        if ($validator->fails()) {
            throw new SyncException('VALIDATION', (string) $validator->errors()->first());
        }

        $incoming ??= CarbonImmutable::now();

        if ($existing !== null && ! $this->lww->incomingWins(
            $incoming,
            $device->id,
            $existing->client_updated_at,
            $existing->origin_device_id,
        )) {
            return SyncResult::conflict(
                (int) ($existing->server_revision ?? 0),
                WireFormat::material($existing),
                'Une version plus récente existe sur le serveur.',
                'STALE_WRITE',
            );
        }

        $requestedTotal = (int) $payload['total_quantity'];
        $currentTotal = (int) ($existing?->total_quantity ?? 0);
        $engaged = $existing !== null
            ? $currentTotal - $this->stock->rawAvailableFor($existing->id)
            : 0;

        if ($requestedTotal < $engaged) {
            throw new SyncException(
                'MATERIAL_QUANTITY_TOO_LOW',
                'Le stock total ne peut pas être inférieur aux '.$engaged.' pièces déjà sorties.',
            );
        }

        $material = $existing ?? new Material(['id' => $materialId]);
        $material->fill([
            'city_id' => config('poteau.default_city_id'),
            'name' => $payload['name'],
            'detail' => $payload['detail'] ?? null,
            'total_quantity' => $requestedTotal,
            'is_active' => array_key_exists('is_active', $payload)
                ? (bool) $payload['is_active']
                : true,
            'client_updated_at' => $incoming,
            'origin_device_id' => $device->id,
            'deleted_at' => null,
        ]);

        $material->save();

        $revision = $this->revisions->next(
            'material',
            $material->id,
            (string) ($operation['op_id'] ?? ''),
            RevisionChangeKind::Upsert,
        );

        $material->forceFill(['server_revision' => $revision])->save();

        return SyncResult::applied($revision, WireFormat::material($material));
    }

    /**
     * @param  array<string, mixed>  $operation
     */
    private function client(array $operation, User $user, Device $device): SyncResult
    {
        $payload = (array) $operation['payload'];
        $clientId = (string) $operation['entity_id'];
        $existing = Client::query()->find($clientId);
        [$incoming, $clockSkew] = $this->lww->parseIncoming(
            $operation['client_updated_at'] ?? null
        );

        if ($clockSkew && $incoming !== null) {
            $this->conflicts->record(
                SyncConflictType::ClockSkew,
                ['incoming' => $operation['client_updated_at'] ?? null],
                'client',
                $clientId,
            );
        }

        if (($operation['action'] ?? 'upsert') === 'delete') {
            $this->assertOwner($user);

            if ($existing === null) {
                throw new SyncException('CLIENT_NOT_FOUND', 'Client introuvable.');
            }

            $incoming ??= CarbonImmutable::now();

            if (! $this->lww->incomingWins(
                $incoming,
                $device->id,
                $existing->client_updated_at,
                $existing->origin_device_id,
            )) {
                return SyncResult::conflict(
                    (int) ($existing->server_revision ?? 0),
                    WireFormat::client($existing),
                    'Une version plus récente existe sur le serveur.',
                    'STALE_WRITE',
                );
            }

            $existing->forceFill([
                'deleted_at' => CarbonImmutable::now(),
                'client_updated_at' => $incoming,
                'origin_device_id' => $device->id,
            ])->save();

            $revision = $this->revisions->next(
                'client',
                $existing->id,
                (string) ($operation['op_id'] ?? ''),
                RevisionChangeKind::Delete,
            );

            $existing->forceFill(['server_revision' => $revision])->save();

            return SyncResult::applied($revision, WireFormat::client($existing));
        }

        $validator = Validator::make($payload, [
            'type' => ['required', 'in:individual,company'],
            'name' => ['required', 'string', 'max:255'],
            'ifu' => ['nullable', 'string', 'max:100'],
            'phone' => ['nullable', 'string', 'max:50'],
            'whatsapp' => ['nullable', 'string', 'max:50'],
        ]);

        if ($validator->fails()) {
            throw new SyncException('VALIDATION', (string) $validator->errors()->first());
        }

        $incoming ??= CarbonImmutable::now();

        if ($existing !== null && ! $this->lww->incomingWins(
            $incoming,
            $device->id,
            $existing->client_updated_at,
            $existing->origin_device_id,
        )) {
            return SyncResult::conflict(
                (int) ($existing->server_revision ?? 0),
                WireFormat::client($existing),
                'Une version plus récente existe sur le serveur.',
                'STALE_WRITE',
            );
        }

        $client = $existing ?? new Client(['id' => $clientId]);
        $client->fill([
            'city_id' => config('poteau.default_city_id'),
            'type' => $payload['type'],
            'name' => $payload['name'],
            'ifu' => $this->nullableString($payload['ifu'] ?? null),
            'phone' => $this->nullableString($payload['phone'] ?? null),
            'whatsapp' => $this->nullableString($payload['whatsapp'] ?? null),
            'client_updated_at' => $incoming,
            'origin_device_id' => $device->id,
            'deleted_at' => null,
        ]);

        $client->save();

        $revision = $this->revisions->next(
            'client',
            $client->id,
            (string) ($operation['op_id'] ?? ''),
            RevisionChangeKind::Upsert,
        );

        $client->forceFill(['server_revision' => $revision])->save();

        return SyncResult::applied($revision, WireFormat::client($client));
    }

    /**
     * @param  array<string, mixed>  $operation
     */
    private function note(array $operation, User $user, Device $device): SyncResult
    {
        $payload = (array) $operation['payload'];
        $noteId = (string) $operation['entity_id'];
        $existing = Note::query()->find($noteId);
        [$incoming, $clockSkew] = $this->lww->parseIncoming(
            $operation['client_updated_at'] ?? null
        );

        if ($clockSkew && $incoming !== null) {
            $this->conflicts->record(
                SyncConflictType::ClockSkew,
                ['incoming' => $operation['client_updated_at'] ?? null],
                'note',
                $noteId,
            );
        }

        if (($operation['action'] ?? 'upsert') === 'delete') {
            if ($existing === null) {
                throw new SyncException('NOTE_NOT_FOUND', 'Note introuvable.');
            }

            if (! $user->isOwner() && $existing->user_id !== $user->id) {
                throw new SyncException('NOTE_DELETE_FORBIDDEN', 'Vous ne pouvez pas supprimer cette note.');
            }

            $incoming ??= CarbonImmutable::now();

            if (! $this->lww->incomingWins(
                $incoming,
                $device->id,
                $existing->client_updated_at,
                $existing->origin_device_id,
            )) {
                return SyncResult::conflict(
                    (int) ($existing->server_revision ?? 0),
                    WireFormat::note($existing),
                    'Une version plus récente existe sur le serveur.',
                    'STALE_WRITE',
                );
            }

            $existing->forceFill([
                'deleted_at' => CarbonImmutable::now(),
                'client_updated_at' => $incoming,
                'origin_device_id' => $device->id,
            ])->save();

            $revision = $this->revisions->next(
                'note',
                $existing->id,
                (string) ($operation['op_id'] ?? ''),
                RevisionChangeKind::Delete,
            );

            $existing->forceFill(['server_revision' => $revision])->save();

            return SyncResult::applied($revision, WireFormat::note($existing));
        }

        $validator = Validator::make($payload, [
            'text' => ['required', 'string'],
            'author' => ['nullable', 'string', 'max:100'],
            'author_role' => ['required', 'in:owner,employee'],
        ]);

        if ($validator->fails()) {
            throw new SyncException('VALIDATION', (string) $validator->errors()->first());
        }

        $incoming ??= CarbonImmutable::now();

        if ($existing !== null && ! $this->lww->incomingWins(
            $incoming,
            $device->id,
            $existing->client_updated_at,
            $existing->origin_device_id,
        )) {
            return SyncResult::conflict(
                (int) ($existing->server_revision ?? 0),
                WireFormat::note($existing),
                'Une version plus récente existe sur le serveur.',
                'STALE_WRITE',
            );
        }

        $note = $existing ?? new Note(['id' => $noteId]);
        $note->fill([
            'city_id' => config('poteau.default_city_id'),
            'text' => $payload['text'],
            'author_name' => $payload['author'] ?? $user->name,
            'author_role' => $payload['author_role'],
            'user_id' => $existing?->user_id ?? $user->id,
            'note_created_at' => $existing?->note_created_at
                ?? DateCodec::parseTimestamp($payload['created_at'] ?? null)
                ?? CarbonImmutable::now(),
            'client_updated_at' => $incoming,
            'origin_device_id' => $device->id,
            'deleted_at' => null,
        ]);

        $note->save();

        $revision = $this->revisions->next(
            'note',
            $note->id,
            (string) ($operation['op_id'] ?? ''),
            RevisionChangeKind::Upsert,
        );

        $note->forceFill(['server_revision' => $revision])->save();

        return SyncResult::applied($revision, WireFormat::note($note));
    }

    /**
     * @param  array<string, mixed>  $operation
     */
    private function auditEntry(array $operation, User $user, Device $device): SyncResult
    {
        $payload = (array) $operation['payload'];
        $entryId = (string) $operation['entity_id'];

        $validator = Validator::make($payload, [
            'id' => ['required', 'uuid'],
            'document_id' => ['nullable', 'uuid'],
            'at' => ['required', 'date'],
            'user_name' => ['nullable', 'string', 'max:100'],
            'field' => ['nullable', 'string', 'max:100'],
            'old_value' => ['nullable', 'string'],
            'new_value' => ['nullable', 'string'],
        ]);

        if ($validator->fails()) {
            throw new SyncException('VALIDATION', (string) $validator->errors()->first());
        }

        $existing = AuditEntry::query()->find($entryId);

        if ($existing !== null) {
            return SyncResult::applied(
                (int) ($existing->server_revision ?? 0),
                WireFormat::auditEntry($existing),
            );
        }

        if (($payload['document_id'] ?? null) !== null
            && ! Document::query()->whereKey($payload['document_id'])->exists()) {
            throw new SyncException('DOCUMENT_NOT_FOUND', 'Document introuvable pour cette entrée d\'audit.');
        }

        $at = DateCodec::parseTimestamp($payload['at']) ?? CarbonImmutable::now();

        $entry = AuditEntry::query()->create([
            'id' => $entryId,
            'document_id' => $payload['document_id'] ?? null,
            'occurred_at' => $at,
            'user_name' => $payload['user_name'] ?? $user->name,
            'user_id' => $user->id,
            'field' => $payload['field'] ?? null,
            'old_value' => $payload['old_value'] ?? null,
            'new_value' => $payload['new_value'] ?? null,
            'source' => 'client',
            'origin_device_id' => $device->id,
            'client_created_at' => $at,
        ]);

        $revision = $this->revisions->next(
            'audit_entry',
            $entry->id,
            (string) ($operation['op_id'] ?? ''),
            RevisionChangeKind::Append,
        );

        $entry->forceFill(['server_revision' => $revision])->save();

        return SyncResult::applied($revision, WireFormat::auditEntry($entry));
    }

    /**
     * @param  array<string, mixed>  $operation
     */
    private function stockMovement(array $operation, User $user, Device $device): SyncResult
    {
        $payload = (array) $operation['payload'];
        $movementId = (string) $operation['entity_id'];

        $validator = Validator::make($payload, [
            'id' => ['required', 'uuid'],
            'material_id' => ['nullable', 'uuid'],
            'type' => ['required', 'in:out,returned,sale,adjustment'],
            'quantity' => ['required', 'integer'],
            'document_id' => ['nullable', 'uuid'],
            'document_number' => ['nullable', 'string', 'max:50'],
            'date' => ['required', 'date'],
            'user_name' => ['nullable', 'string', 'max:100'],
        ]);

        if ($validator->fails()) {
            throw new SyncException('VALIDATION', (string) $validator->errors()->first());
        }

        $existing = StockMovement::query()->find($movementId);

        if ($existing !== null) {
            return SyncResult::applied(
                (int) ($existing->server_revision ?? 0),
                WireFormat::stockMovement($existing),
            );
        }

        if (($payload['material_id'] ?? null) !== null
            && ! Material::query()->whereKey($payload['material_id'])->exists()) {
            throw new SyncException('MATERIAL_NOT_FOUND', 'Matériel introuvable pour ce mouvement.');
        }

        if (($payload['document_id'] ?? null) !== null
            && ! Document::query()->whereKey($payload['document_id'])->exists()) {
            throw new SyncException('DOCUMENT_NOT_FOUND', 'Document introuvable pour ce mouvement.');
        }

        $movement = StockMovement::query()->create([
            'id' => $movementId,
            'material_id' => $payload['material_id'] ?? null,
            'type' => $payload['type'],
            'quantity' => (int) $payload['quantity'],
            'document_id' => $payload['document_id'] ?? null,
            'document_number' => $payload['document_number'] ?? null,
            'occurred_at' => DateCodec::parseTimestamp($payload['date']) ?? CarbonImmutable::now(),
            'user_name' => $payload['user_name'] ?? $user->name,
            'user_id' => $user->id,
            'origin_device_id' => $device->id,
            'client_created_at' => CarbonImmutable::now(),
        ]);

        $revision = $this->revisions->next(
            'stock_movement',
            $movement->id,
            (string) ($operation['op_id'] ?? ''),
            RevisionChangeKind::Append,
        );

        $movement->forceFill(['server_revision' => $revision])->save();

        return SyncResult::applied($revision, WireFormat::stockMovement($movement));
    }

    private function assertOwner(User $user): void
    {
        if (! $user->isOwner()) {
            throw new SyncException(
                'OWNER_ONLY',
                'Action réservée au propriétaire.',
                SyncOperationStatus::Rejected,
            );
        }
    }

    private function nullableString(mixed $value): ?string
    {
        if ($value === null) {
            return null;
        }

        $trimmed = trim((string) $value);

        return $trimmed === '' ? null : $trimmed;
    }
}
