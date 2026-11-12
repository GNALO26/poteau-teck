<?php

namespace App\Services;

use App\Enums\DocumentStatus;
use App\Enums\DocumentType;
use App\Enums\PriceMode;
use App\Enums\RevisionChangeKind;
use App\Enums\SyncConflictType;
use App\Enums\SyncOperationStatus;
use App\Models\Client;
use App\Models\Device;
use App\Models\Document;
use App\Models\DocumentContact;
use App\Models\DocumentLine;
use App\Models\LineReturn;
use App\Models\Material;
use App\Models\Payment;
use App\Models\User;
use App\Services\Sync\ConflictService;
use App\Services\Sync\LwwResolver;
use App\Services\Sync\RevisionService;
use App\Services\Sync\SyncException;
use App\Services\Sync\SyncResult;
use App\Support\DateCodec;
use App\Support\WireFormat;
use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Validator;
use Illuminate\Validation\ValidationException;

final class DocumentService
{
    public function __construct(
        private readonly StockService $stock,
        private readonly NumberRangeService $numbers,
        private readonly RevisionService $revisions,
        private readonly LwwResolver $lww,
        private readonly ConflictService $conflicts,
    ) {
    }

    /**
     * @param  array<string, mixed>  $operation
     */
    public function handleOperation(
        array $operation,
        User $user,
        Device $device,
        bool $bootstrap,
    ): SyncResult {
        $documentId = (string) $operation['entity_id'];
        $payload = (array) ($operation['payload'] ?? []);

        if (($payload['id'] ?? null) !== $documentId) {
            throw new SyncException('ID_MISMATCH', 'L\'identifiant du document ne correspond pas au payload.');
        }

        if (($operation['action'] ?? 'upsert') !== 'delete') {
            $payload = $this->validatePayload($payload);
        }

        $existing = Document::query()
            ->with(['lines.returns', 'contacts', 'payments', 'returns'])
            ->find($documentId);

        [$incomingUpdatedAt, $clockSkew] = $this->lww->parseIncoming(
            $operation['client_updated_at'] ?? ($payload['client_updated_at'] ?? null)
        );

        if ($clockSkew && $incomingUpdatedAt !== null) {
            $this->conflicts->record(
                SyncConflictType::ClockSkew,
                ['incoming' => $operation['client_updated_at'] ?? null],
                'document',
                $documentId,
                $documentId,
            );
        }

        if (($operation['action'] ?? 'upsert') === 'delete') {
            return $this->softDelete($existing, $user, $device, $incomingUpdatedAt);
        }

        if ($existing !== null && $payload['type'] !== $existing->type->value) {
            throw new SyncException('TYPE_CHANGED', 'Le type d\'un document ne peut pas changer.');
        }

        if ($existing !== null && $existing->is_deleted) {
            if ((bool) ($payload['is_deleted'] ?? false)) {
                return SyncResult::applied(
                    (int) $existing->server_revision,
                    WireFormat::document($existing),
                );
            }

            throw new SyncException('DOCUMENT_DELETED', 'Ce document a été supprimé.');
        }

        if ($existing !== null && $existing->isClosed()) {
            if ((bool) ($payload['is_deleted'] ?? false)) {
                return $this->softDelete($existing, $user, $device, $incomingUpdatedAt);
            }

            return SyncResult::conflict(
                (int) $existing->server_revision,
                WireFormat::document($existing),
                'Ce document est fermé et ne peut plus être modifié.',
                'DOCUMENT_CLOSED',
            );
        }

        $incomingUpdatedAt ??= CarbonImmutable::now();
        $incomingDevice = $device->id;

        if ($existing !== null && ! $this->lww->incomingWins(
            $incomingUpdatedAt,
            $incomingDevice,
            $existing->client_updated_at,
            $existing->origin_device_id,
        )) {
            $warnings = $this->insertAppendOnlyChildren(
                $existing,
                $payload,
                $user,
                $device,
                false,
            );

            $existing->refresh()->load(['lines.returns', 'contacts', 'payments', 'returns']);

            return SyncResult::conflict(
                (int) $existing->server_revision,
                WireFormat::document($existing),
                'Une version plus récente existe sur le serveur.',
                'STALE_WRITE',
                $warnings,
            );
        }

        $document = $this->upsertDocument(
            $payload,
            $operation,
            $existing,
            $user,
            $device,
            $bootstrap,
            $incomingUpdatedAt,
        );

        return SyncResult::applied(
            (int) $document->server_revision,
            WireFormat::document($document),
            $document->stock_to_verify ? [[
                'code' => 'STOCK_TO_VERIFY',
                'document_id' => $document->id,
                'message' => 'Le stock doit être vérifié sur ce document.',
            ]] : [],
        );
    }

    /**
     * @param  array<string, mixed>  $payload
     * @param  array<string, mixed>  $operation
     */
    private function upsertDocument(
        array $payload,
        array $operation,
        ?Document $existing,
        User $user,
        Device $device,
        bool $bootstrap,
        CarbonImmutable $incomingUpdatedAt,
    ): Document {
        $type = DocumentType::from($payload['type']);
        $status = DocumentStatus::from($payload['status'] ?? 'open');
        $number = trim((string) $payload['number']);

        $this->assertNumberFormat($number, $type);
        $numberValue = (int) substr(strrchr($number, '-'), 1);

        if ($existing !== null && $existing->number !== $number) {
            throw new SyncException('NUMBER_IMMUTABLE', 'Le numéro d\'un document ne peut pas changer.');
        }

        $duplicateNumber = Document::query()
            ->where('type', $type->value)
            ->where('number', $number)
            ->when($existing !== null, fn ($query) => $query->where('id', '!=', $existing->id))
            ->exists();

        if ($duplicateNumber) {
            $this->conflicts->record(
                SyncConflictType::NumberDuplicate,
                ['number' => $number, 'type' => $type->value],
                'document',
                $payload['id'],
                $payload['id'],
            );

            throw new SyncException(
                'NUMBER_DUPLICATE',
                'Ce numéro est déjà utilisé : '.$number.'.',
                SyncOperationStatus::Conflict,
            );
        }

        $rangeId = $existing?->number_range_id;

        if ($existing === null) {
            $range = $this->numbers->findForNumber($device, $type, $numberValue);

            if ($range === null && ! $bootstrap) {
                throw new SyncException(
                    'NUMBER_NOT_IN_RANGE',
                    'Ce numéro n\'appartient pas à une plage réservée à cet appareil.',
                    SyncOperationStatus::Conflict,
                );
            }

            $rangeId = $range?->id;
        }

        $departure = DateCodec::parseDate($payload['departure_date']);
        $plannedReturn = DateCodec::parseDate($payload['planned_return_date']);

        if ($departure === null || $plannedReturn === null) {
            throw new SyncException('DATES_REQUIRED', 'Les dates de départ et de retour sont obligatoires.');
        }

        if ($plannedReturn->lessThan($departure)) {
            throw new SyncException('DATES_INVALID', 'Le retour prévu ne peut pas précéder le départ.');
        }

        $discount = (int) ($payload['discount'] ?? 0);
        $deposit = (int) ($payload['deposit'] ?? 0);

        if ($discount < 0 || $deposit < 0) {
            throw new SyncException('AMOUNT_INVALID', 'La remise et la caution doivent être positives.');
        }

        $lines = $this->prepareLines($payload['lines']);
        $total = array_sum(array_column($lines, 'amount'));

        if ($discount > $total) {
            throw new SyncException('DISCOUNT_TOO_HIGH', 'La remise dépasse le montant total.');
        }

        $this->assertQuoteHasNoChildren($type, $payload);
        $this->assertMaterialsExist($lines);

        $stockWarnings = $type->isInvoice()
            ? $this->stock->validateDocumentLines($lines, $existing?->id, true)
            : [];

        $allPayments = $this->mergedPayments($existing, $payload['payments'] ?? []);
        $allReturns = $this->mergedReturns($existing, $payload['returns'] ?? []);

        $this->validateChildren(
            $type,
            $lines,
            $allPayments,
            $allReturns,
            (string) $payload['id'],
        );

        $payable = max(0, $total - $discount);
        $paid = array_sum(array_column($allPayments, 'amount'));

        if ($type->isInvoice() && $paid > $payable) {
            $this->conflicts->record(
                SyncConflictType::OverPayment,
                ['paid' => $paid, 'payable' => $payable],
                'document',
                $payload['id'],
                $payload['id'],
            );
        }

        if ($status === DocumentStatus::Closed
            && (! $this->allLinesReturned($lines, $allReturns) || $payable > $paid)) {
            throw new SyncException(
                'DOCUMENT_CLOSE_INVALID',
                'La fermeture exige que tout le matériel soit rendu et que le reste à payer soit nul.',
                SyncOperationStatus::Conflict,
            );
        }

        if ($type->isInvoice() && ($payload['origin_document_id'] ?? null) !== null) {
            $originDuplicate = Document::query()
                ->where('type', DocumentType::Invoice->value)
                ->where('origin_document_id', $payload['origin_document_id'])
                ->when($existing !== null, fn ($query) => $query->where('id', '!=', $existing->id))
                ->exists();

            if ($originDuplicate) {
                throw new SyncException(
                    'ORIGIN_DUPLICATE',
                    'Ce devis a déjà été transformé en facture.',
                    SyncOperationStatus::Conflict,
                );
            }
        }

        $document = $existing ?? new Document(['id' => $payload['id']]);
        $isNew = ! $document->exists;

        $clientId = $payload['client_id'] ?? null;

        if ($clientId !== null && ! Client::query()->whereKey($clientId)->exists()) {
            $clientId = null;
        }

        $document->fill([
            'city_id' => config('poteau.default_city_id'),
            'type' => $type,
            'number' => $number,
            'number_value' => $numberValue,
            'number_range_id' => $rangeId,
            'client_id' => $clientId,
            'client_name' => $payload['client_name'],
            'client_type' => $payload['client_type'] ?? 'individual',
            'client_ifu' => $payload['client_ifu'] ?? null,
            'client_phone' => $payload['client_phone'] ?? null,
            'client_whatsapp' => $payload['client_whatsapp'] ?? null,
            'site' => $payload['site'] ?? null,
            'departure_date' => $departure,
            'planned_return_date' => $plannedReturn,
            'slab_date' => DateCodec::parseDate($payload['slab_date'] ?? null),
            'transport' => $payload['transport'] ?? null,
            'contract_enabled' => (bool) ($payload['contract_enabled'] ?? false),
            'contract_text' => $payload['contract_text'] ?? null,
            'other_info' => $payload['other_info'] ?? null,
            'deposit' => $deposit,
            'discount' => $discount,
            'status' => $status,
            'valid_until' => DateCodec::parseDate($payload['valid_until'] ?? null),
            'origin_document_id' => $payload['origin_document_id'] ?? null,
            'created_by' => $existing?->created_by ?? ($payload['created_by'] ?? $user->name),
            'created_by_user_id' => $existing?->created_by_user_id ?? $user->id,
            'document_created_at' => $existing?->document_created_at
                ?? DateCodec::parseTimestamp($payload['created_at'] ?? null)
                ?? CarbonImmutable::now(),
            'closed_at' => $status === DocumentStatus::Closed
                ? ($existing?->closed_at ?? CarbonImmutable::now())
                : null,
            'is_deleted' => false,
            'deleted_at' => null,
            'stock_to_verify' => (bool) ($existing?->stock_to_verify ?? false)
                || (bool) ($payload['stock_to_verify'] ?? false)
                || $stockWarnings !== [],
            'client_updated_at' => $incomingUpdatedAt,
            'origin_device_id' => $device->id,
        ]);

        $document->save();

        $this->saveLines($document, $lines);
        $this->saveContacts($document, $payload['contacts'] ?? []);

        $this->insertAppendOnlyChildren($document, $payload, $user, $device, true, true);

        $document->refresh()->load(['lines.returns', 'contacts', 'payments', 'returns']);

        $this->flagStockConflicts($document);

        $revision = $this->revisions->next(
            'document',
            $document->id,
            (string) ($operation['op_id'] ?? ''),
            RevisionChangeKind::Upsert,
        );

        $document->forceFill(['server_revision' => $revision])->save();

        return $document->refresh()->load([
            'lines.returns',
            'contacts',
            'payments',
            'returns',
        ]);
    }

    private function softDelete(
        ?Document $document,
        User $user,
        Device $device,
        ?CarbonImmutable $incomingUpdatedAt,
    ): SyncResult {
        if ($document === null) {
            throw new SyncException('DOCUMENT_NOT_FOUND', 'Document introuvable.');
        }

        if (! $user->isOwner()) {
            throw new SyncException('OWNER_ONLY', 'Seul le propriétaire peut supprimer une facture.');
        }

        if (! $document->isInvoice() || ! $document->isClosed()) {
            throw new SyncException(
                'DELETE_CLOSED_ONLY',
                'Seule une facture fermée peut être supprimée.',
            );
        }

        if ($document->is_deleted) {
            return SyncResult::applied(
                (int) $document->server_revision,
                WireFormat::document($document),
            );
        }

        if ($incomingUpdatedAt !== null && ! $this->lww->incomingWins(
            $incomingUpdatedAt,
            $device->id,
            $document->client_updated_at,
            $document->origin_device_id,
        )) {
            return SyncResult::conflict(
                (int) $document->server_revision,
                WireFormat::document($document),
                'Une version plus récente existe sur le serveur.',
                'STALE_WRITE',
            );
        }

        $document->forceFill([
            'is_deleted' => true,
            'deleted_at' => CarbonImmutable::now(),
            'client_updated_at' => $incomingUpdatedAt ?? CarbonImmutable::now(),
            'origin_device_id' => $device->id,
        ])->save();

        $revision = $this->revisions->next(
            'document',
            $document->id,
            null,
            RevisionChangeKind::Delete,
        );

        $document->forceFill(['server_revision' => $revision])->save();

        return SyncResult::applied(
            $revision,
            WireFormat::document($document->refresh()),
        );
    }

    /**
     * @param  array<string, mixed>  $payload
     * @return array<string, mixed>
     */
    private function validatePayload(array $payload): array
    {
        $validator = Validator::make($payload, [
            'id' => ['required', 'uuid'],
            'type' => ['required', 'in:invoice,quote'],
            'number' => ['required', 'string', 'regex:/^(FAC|DEV)-\d{4,}$/'],
            'client_name' => ['required', 'string'],
            'client_type' => ['nullable', 'in:individual,company'],
            'client_id' => ['nullable', 'uuid'],
            'departure_date' => ['required', 'date'],
            'planned_return_date' => ['required', 'date'],
            'slab_date' => ['nullable', 'date'],
            'valid_until' => ['nullable', 'date'],
            'origin_document_id' => ['nullable', 'uuid'],
            'deposit' => ['nullable', 'integer', 'min:0'],
            'discount' => ['nullable', 'integer', 'min:0'],
            'status' => ['nullable', 'in:open,closed'],
            'lines' => ['required', 'array', 'min:1'],
            'lines.*.id' => ['required', 'uuid'],
            'lines.*.material_id' => ['nullable', 'uuid'],
            'lines.*.designation' => ['required', 'string'],
            'lines.*.quantity' => ['required', 'integer', 'min:1'],
            'lines.*.price_mode' => ['required', 'in:day,unit,fixed'],
            'lines.*.unit_price' => ['required', 'integer', 'min:0'],
            'lines.*.days' => ['nullable', 'integer', 'min:0'],
            'lines.*.sold' => ['nullable', 'boolean'],
            'payments' => ['sometimes', 'array'],
            'payments.*.id' => ['required', 'uuid'],
            'payments.*.amount' => ['required', 'integer', 'min:1'],
            'payments.*.date' => ['required', 'date'],
            'returns' => ['sometimes', 'array'],
            'returns.*.id' => ['required', 'uuid'],
            'returns.*.line_id' => ['required', 'uuid'],
            'returns.*.quantity' => ['required', 'integer', 'min:1'],
            'returns.*.date' => ['required', 'date'],
            'contacts' => ['sometimes', 'array'],
        ]);

        if ($validator->fails()) {
            throw new SyncException(
                'VALIDATION',
                (string) $validator->errors()->first(),
            );
        }

        return $payload;
    }

    private function assertNumberFormat(string $number, DocumentType $type): void
    {
        $prefix = strtoupper((string) strstr($number, '-', true));

        if ($prefix !== $type->prefix()) {
            throw new SyncException(
                'NUMBER_PREFIX_INVALID',
                'Le préfixe du numéro ne correspond pas au type de document.',
            );
        }
    }

    /**
     * @param  array<int, array<string, mixed>>  $rawLines
     * @return array<int, array<string, mixed>>
     */
    private function prepareLines(array $rawLines): array
    {
        $lines = [];

        foreach ($rawLines as $position => $raw) {
            $mode = PriceMode::from($raw['price_mode']);
            $quantity = (int) $raw['quantity'];
            $unitPrice = (int) $raw['unit_price'];
            $days = (int) ($raw['days'] ?? 0);

            if ($mode === PriceMode::Day && $days < 1) {
                throw new SyncException('DAYS_REQUIRED', 'Le mode par jour exige au moins un jour.');
            }

            $lines[] = [
                'id' => $raw['id'],
                'material_id' => $raw['material_id'] ?? null,
                'designation' => $raw['designation'],
                'detail' => $raw['detail'] ?? null,
                'quantity' => $quantity,
                'price_mode' => $mode,
                'unit_price' => $unitPrice,
                'days' => $days,
                'period_label' => $raw['period_label'] ?? null,
                'sold' => (bool) ($raw['sold'] ?? false),
                'amount' => $mode->amount($quantity, $unitPrice, $days),
                'position' => $position,
            ];
        }

        return $lines;
    }

    /**
     * @param  array<int, array<string, mixed>>  $lines
     */
    private function assertMaterialsExist(array $lines): void
    {
        $ids = collect($lines)
            ->pluck('material_id')
            ->filter()
            ->unique()
            ->values();

        if ($ids->isEmpty()) {
            return;
        }

        $materials = Material::query()->whereIn('id', $ids)->get()->keyBy('id');

        foreach ($ids as $id) {
            $material = $materials->get($id);

            if ($material === null) {
                throw new SyncException('MATERIAL_NOT_FOUND', 'Matériel introuvable : '.$id.'.');
            }

            if ($material->deleted_at !== null) {
                throw new SyncException('MATERIAL_DELETED', 'Ce matériel a été retiré : '.$material->name.'.');
            }
        }
    }

    /**
     * @param  array<string, mixed>  $payload
     */
    private function assertQuoteHasNoChildren(DocumentType $type, array $payload): void
    {
        if (! $type->isQuote()) {
            return;
        }

        if (($payload['payments'] ?? []) !== [] || ($payload['returns'] ?? []) !== []) {
            throw new SyncException(
                'QUOTE_HAS_CHILDREN',
                'Un devis ne peut pas avoir de paiement ni de retour.',
            );
        }
    }

    /**
     * @param  array<int, array<string, mixed>>  $lines
     * @param  array<int, array<string, mixed>>  $payments
     * @param  array<int, array<string, mixed>>  $returns
     */
    private function validateChildren(
        DocumentType $type,
        array $lines,
        array $payments,
        array $returns,
        string $documentId,
    ): void {
        if ($type->isQuote()) {
            if ($payments !== [] || $returns !== []) {
                throw new SyncException(
                    'QUOTE_HAS_CHILDREN',
                    'Un devis ne peut pas avoir de paiement ni de retour.',
                );
            }

            return;
        }

        $today = CarbonImmutable::now(config('poteau.business_timezone'))->toDateString();

        foreach ($payments as $payment) {
            $date = DateCodec::date($payment['date']);

            if ($date === null || $date > $today) {
                throw new SyncException('PAYMENT_DATE_INVALID', 'La date du paiement est invalide.');
            }

            if ((int) $payment['amount'] <= 0) {
                throw new SyncException('PAYMENT_AMOUNT_INVALID', 'Le montant du paiement doit être positif.');
            }
        }

        $linesById = collect($lines)->keyBy('id');
        $returnedByLine = [];

        foreach ($returns as $return) {
            $line = $linesById->get($return['line_id']);

            if ($line === null) {
                throw new SyncException(
                    'RETURN_LINE_MISSING',
                    'La ligne retournée n\'existe pas sur ce document.',
                );
            }

            if ($line['material_id'] === null || $line['sold']) {
                throw new SyncException(
                    'RETURN_NOT_ALLOWED',
                    'Cette ligne ne peut pas faire l\'objet d\'un retour.',
                );
            }

            $date = DateCodec::date($return['date']);

            if ($date === null || $date > $today) {
                throw new SyncException('RETURN_DATE_INVALID', 'La date du retour est invalide.');
            }

            $returnedByLine[$line['id']] = (int) ($returnedByLine[$line['id']] ?? 0)
                + (int) $return['quantity'];
        }

        foreach ($returnedByLine as $lineId => $quantity) {
            $line = $linesById->get($lineId);

            if ($quantity > (int) $line['quantity']) {
                $this->conflicts->record(
                    SyncConflictType::OverReturn,
                    ['line_id' => $lineId, 'returned' => $quantity, 'quantity' => $line['quantity']],
                    'document',
                    $documentId,
                    $documentId,
                );

                throw new SyncException(
                    'OVER_RETURN',
                    'La quantité rendue dépasse la quantité facturée.',
                    SyncOperationStatus::Conflict,
                );
            }
        }
    }

    /**
     * @param  array<int, array<string, mixed>>  $preparedLines
     */
    private function saveLines(Document $document, array $preparedLines): void
    {
        $incomingIds = [];

        foreach ($preparedLines as $line) {
            $existingLine = DocumentLine::query()->find($line['id']);

            if ($existingLine !== null && $existingLine->document_id !== $document->id) {
                throw new SyncException(
                    'LINE_OWNERSHIP',
                    'Cette ligne appartient à un autre document.',
                );
            }

            DocumentLine::query()->updateOrCreate(
                ['id' => $line['id']],
                [
                    'document_id' => $document->id,
                    'material_id' => $line['material_id'],
                    'designation' => $line['designation'],
                    'detail' => $line['detail'],
                    'quantity' => $line['quantity'],
                    'price_mode' => $line['price_mode'],
                    'unit_price' => $line['unit_price'],
                    'days' => $line['days'],
                    'period_label' => $line['period_label'],
                    'sold' => $line['sold'],
                    'amount' => $line['amount'],
                    'position' => $line['position'],
                ],
            );

            $incomingIds[] = $line['id'];
        }

        $removed = DocumentLine::query()
            ->where('document_id', $document->id)
            ->whereNotIn('id', $incomingIds)
            ->get();

        foreach ($removed as $line) {
            if ($line->returns()->exists()) {
                $this->conflicts->record(
                    SyncConflictType::LineWithReturns,
                    ['line_id' => $line->id],
                    'document',
                    $document->id,
                    $document->id,
                );

                continue;
            }

            $line->delete();
        }
    }

    /**
     * @param  array<int, array<string, mixed>>  $contacts
     */
    private function saveContacts(Document $document, array $contacts): void
    {
        DocumentContact::query()->where('document_id', $document->id)->delete();

        foreach (array_values($contacts) as $position => $contact) {
            DocumentContact::query()->create([
                'document_id' => $document->id,
                'position' => $position,
                'role' => $contact['role'] ?? null,
                'name' => $contact['name'] ?? null,
                'phone' => $contact['phone'] ?? null,
            ]);
        }
    }

    /**
     * @param  array<string, mixed>  $payload
     * @return array<int, array<string, mixed>>
     */
    private function insertAppendOnlyChildren(
        Document $document,
        array $payload,
        User $user,
        Device $device,
        bool $strict,
        bool $allowClosedChildren = false,
    ): array {
        $warnings = [];

        if ($document->isQuote()) {
            return $warnings;
        }

        foreach (($payload['payments'] ?? []) as $payment) {
            $existing = Payment::query()->find($payment['id']);

            if ($existing !== null) {
                if ($existing->document_id !== $document->id
                    || (int) $existing->amount !== (int) $payment['amount']
                    || DateCodec::date($existing->paid_on) !== DateCodec::date($payment['date'])) {
                    $warnings[] = [
                        'code' => 'APPEND_MISMATCH',
                        'entity' => 'payment',
                        'id' => $payment['id'],
                    ];

                    $this->conflicts->record(
                        SyncConflictType::AppendMismatch,
                        $warnings[array_key_last($warnings)],
                        'document',
                        $document->id,
                        $document->id,
                    );
                }

                continue;
            }

            if ($document->isClosed() && ! $allowClosedChildren) {
                $warnings[] = [
                    'code' => 'DOCUMENT_CLOSED',
                    'entity' => 'payment',
                    'id' => $payment['id'],
                ];

                $this->conflicts->record(
                    SyncConflictType::DocumentClosed,
                    $warnings[array_key_last($warnings)],
                    'document',
                    $document->id,
                    $document->id,
                );

                continue;
            }

            Payment::query()->create([
                'id' => $payment['id'],
                'document_id' => $document->id,
                'amount' => (int) $payment['amount'],
                'paid_on' => DateCodec::parseDate($payment['date']),
                'user_name' => $payment['user_name'] ?? $user->name,
                'user_id' => $user->id,
                'origin_device_id' => $device->id,
                'client_created_at' => DateCodec::parseTimestamp($payment['created_at'] ?? null)
                    ?? CarbonImmutable::now(),
            ]);
        }

        $lineIds = DocumentLine::query()
            ->where('document_id', $document->id)
            ->pluck('id')
            ->all();

        foreach (($payload['returns'] ?? []) as $return) {
            $existing = LineReturn::query()->find($return['id']);

            if ($existing !== null) {
                if ($existing->document_id !== $document->id
                    || $existing->document_line_id !== $return['line_id']
                    || (int) $existing->quantity !== (int) $return['quantity']) {
                    $warnings[] = [
                        'code' => 'APPEND_MISMATCH',
                        'entity' => 'return',
                        'id' => $return['id'],
                    ];

                    $this->conflicts->record(
                        SyncConflictType::AppendMismatch,
                        $warnings[array_key_last($warnings)],
                        'document',
                        $document->id,
                        $document->id,
                    );
                }

                continue;
            }

            if ($document->isClosed() && ! $allowClosedChildren) {
                $warnings[] = [
                    'code' => 'DOCUMENT_CLOSED',
                    'entity' => 'return',
                    'id' => $return['id'],
                ];

                $this->conflicts->record(
                    SyncConflictType::DocumentClosed,
                    $warnings[array_key_last($warnings)],
                    'document',
                    $document->id,
                    $document->id,
                );

                continue;
            }

            if (! in_array($return['line_id'], $lineIds, true)) {
                if ($strict) {
                    throw new SyncException(
                        'RETURN_LINE_MISSING',
                        'La ligne retournée n\'existe pas sur ce document.',
                    );
                }

                $warnings[] = [
                    'code' => 'RETURN_LINE_MISSING',
                    'entity' => 'return',
                    'id' => $return['id'],
                ];

                $this->conflicts->record(
                    SyncConflictType::AppendMismatch,
                    $warnings[array_key_last($warnings)],
                    'document',
                    $document->id,
                    $document->id,
                );

                continue;
            }

            LineReturn::query()->create([
                'id' => $return['id'],
                'document_id' => $document->id,
                'document_line_id' => $return['line_id'],
                'quantity' => (int) $return['quantity'],
                'returned_on' => DateCodec::parseDate($return['date']),
                'user_name' => $return['user_name'] ?? $user->name,
                'user_id' => $user->id,
                'origin_device_id' => $device->id,
                'client_created_at' => DateCodec::parseTimestamp($return['created_at'] ?? null)
                    ?? CarbonImmutable::now(),
            ]);
        }

        return $warnings;
    }

    private function flagStockConflicts(Document $document): void
    {
        if ($document->isQuote()) {
            return;
        }

        $materialIds = $document->lines
            ->pluck('material_id')
            ->filter()
            ->unique()
            ->values();

        $flagged = (bool) $document->stock_to_verify;

        foreach ($materialIds as $materialId) {
            $available = $this->stock->rawAvailableFor((string) $materialId);

            if ($available >= 0) {
                continue;
            }

            $flagged = true;

            $this->conflicts->record(
                SyncConflictType::Stock,
                [
                    'material_id' => $materialId,
                    'available' => $available,
                    'document_id' => $document->id,
                ],
                'document',
                $document->id,
                $document->id,
            );
        }

        if ($flagged && ! $document->stock_to_verify) {
            $document->forceFill(['stock_to_verify' => true])->save();
        }
    }

    /**
     * @param  array<int, array<string, mixed>>  $lines
     * @param  array<int, array<string, mixed>>  $returns
     */
    private function allLinesReturned(array $lines, array $returns): bool
    {
        $returned = [];

        foreach ($returns as $return) {
            $returned[$return['line_id']] = (int) ($returned[$return['line_id']] ?? 0)
                + (int) $return['quantity'];
        }

        foreach ($lines as $line) {
            if ($line['material_id'] === null || $line['sold']) {
                continue;
            }

            $remaining = max(0, (int) $line['quantity'] - (int) ($returned[$line['id']] ?? 0));

            if ($remaining > 0) {
                return false;
            }
        }

        return true;
    }

    /**
     * @param  array<int, array<string, mixed>>  $incoming
     * @return array<int, array<string, mixed>>
     */
    private function mergedPayments(?Document $document, array $incoming): array
    {
        $merged = [];

        foreach ($document?->payments ?? [] as $payment) {
            $merged[$payment->id] = [
                'id' => $payment->id,
                'amount' => (int) $payment->amount,
                'date' => DateCodec::date($payment->paid_on),
            ];
        }

        foreach ($incoming as $payment) {
            $merged[$payment['id']] = [
                'id' => $payment['id'],
                'amount' => (int) $payment['amount'],
                'date' => DateCodec::date($payment['date']),
            ];
        }

        return array_values($merged);
    }

    /**
     * @param  array<int, array<string, mixed>>  $incoming
     * @return array<int, array<string, mixed>>
     */
    private function mergedReturns(?Document $document, array $incoming): array
    {
        $merged = [];

        foreach ($document?->returns ?? [] as $return) {
            $merged[$return->id] = [
                'id' => $return->id,
                'line_id' => $return->document_line_id,
                'quantity' => (int) $return->quantity,
                'date' => DateCodec::date($return->returned_on),
            ];
        }

        foreach ($incoming as $return) {
            $merged[$return['id']] = [
                'id' => $return['id'],
                'line_id' => $return['line_id'],
                'quantity' => (int) $return['quantity'],
                'date' => DateCodec::date($return['date']),
            ];
        }

        return array_values($merged);
    }
}
