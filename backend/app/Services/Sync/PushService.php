<?php

namespace App\Services\Sync;

use App\Enums\SyncConflictType;
use App\Enums\SyncOperationStatus;
use App\Models\Device;
use App\Models\SyncOperation;
use App\Models\User;
use App\Services\DocumentService;
use App\Services\Sync\Handlers\EntityHandlers;
use App\Services\Sync\ConflictService;
use App\Support\PayloadHash;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Validation\ValidationException;
use Throwable;

final class PushService
{
    public function __construct(
        private readonly EntityHandlers $entities,
        private readonly DocumentService $documents,
        private readonly RevisionService $revisions,
        private readonly ConflictService $conflicts,
    ) {
    }

    /**
     * @param  array<string, mixed>  $data
     * @return array<string, mixed>
     */
    public function push(array $data, User $user, Device $device): array
    {
        if (($data['device_id'] ?? null) !== $device->id) {
            throw new SyncException('DEVICE_MISMATCH', 'L\'appareil ne correspond pas au token.');
        }

        $bootstrap = (bool) ($data['bootstrap'] ?? false);
        $results = [];

        foreach ($data['operations'] as $operation) {
            $results[] = $this->processOperation($operation, $user, $device, $bootstrap);
        }

        return [
            'results' => $results,
            'server_revision' => $this->revisions->current(),
            'server_time' => now()->toIso8601String(),
        ];
    }

    /**
     * @param  array<string, mixed>  $operation
     * @return array<string, mixed>
     */
    private function processOperation(
        array $operation,
        User $user,
        Device $device,
        bool $bootstrap,
    ): array {
        $opId = (string) $operation['op_id'];
        $payload = (array) $operation['payload'];
        $payloadHash = PayloadHash::make($payload);

        $existingOperation = SyncOperation::query()->find($opId);

        if ($existingOperation !== null) {
            if (! hash_equals($existingOperation->payload_hash, $payloadHash)) {
                return [
                    'op_id' => $opId,
                    'status' => SyncOperationStatus::Rejected->value,
                    'revision' => 0,
                    'error_code' => 'OP_ID_REUSED',
                    'message' => 'Cet identifiant d\'opération a déjà été utilisé avec un autre contenu.',
                ];
            }

            $stored = $existingOperation->result_json ?? [
                'status' => $existingOperation->status,
                'revision' => (int) ($existingOperation->result_revision ?? 0),
            ];

            if (($stored['status'] ?? null) === SyncOperationStatus::Applied->value) {
                $stored['status'] = SyncOperationStatus::Duplicate->value;
            }

            $stored['duplicate'] = true;

            return ['op_id' => $opId] + $stored;
        }

        try {
            $result = DB::transaction(function () use ($operation, $payload, $user, $device, $bootstrap): array {
                $entity = (string) $operation['entity'];

                $syncResult = $entity === 'document'
                    ? $this->documents->handleOperation($operation, $user, $device, $bootstrap)
                    : $this->entities->handle($entity, $operation, $user, $device);

                $array = $syncResult->toArray();

                SyncOperation::query()->create([
                    'op_id' => (string) $operation['op_id'],
                    'device_id' => $device->id,
                    'user_id' => $user->id,
                    'entity_type' => $entity,
                    'entity_id' => (string) $operation['entity_id'],
                    'action' => (string) $operation['action'],
                    'client_updated_at' => $operation['client_updated_at'] ?? null,
                    'payload_hash' => PayloadHash::make($payload),
                    'status' => $syncResult->status->value,
                    'result_revision' => $syncResult->revision > 0 ? $syncResult->revision : null,
                    'error_code' => $syncResult->errorCode,
                    'result_json' => $array,
                    'received_at' => now(),
                    'applied_at' => now(),
                ]);

                return $array;
            });

            return ['op_id' => $opId] + $result;
        } catch (ValidationException $exception) {
            return $this->persistFailure(
                $operation,
                $user,
                $device,
                SyncOperationStatus::Rejected,
                'VALIDATION',
                $exception->getMessage(),
                ['errors' => $exception->errors()],
            );
        } catch (SyncException $exception) {
            $this->recordServerConflict($operation, $exception);

            return $this->persistFailure(
                $operation,
                $user,
                $device,
                $exception->status,
                $exception->errorCode,
                $exception->getMessage(),
            );
        } catch (Throwable $exception) {
            Log::error('Sync push operation failed', [
                'op_id' => $opId,
                'entity' => $operation['entity'] ?? null,
                'entity_id' => $operation['entity_id'] ?? null,
                'exception' => $exception,
            ]);

            return $this->persistFailure(
                $operation,
                $user,
                $device,
                SyncOperationStatus::Rejected,
                'SERVER_ERROR',
                'Erreur interne pendant la synchronisation.',
            );
        }
    }

    /**
     * @param  array<string, mixed>  $operation
     */
    private function recordServerConflict(
        array $operation,
        SyncException $exception,
    ): void {
        if ($exception->status !== SyncOperationStatus::Conflict) {
            return;
        }

        $type = match ($exception->errorCode) {
            'NUMBER_DUPLICATE', 'NUMBER_NOT_IN_RANGE', 'NUMBER_IMMUTABLE' => SyncConflictType::NumberDuplicate,
            'OVER_RETURN' => SyncConflictType::OverReturn,
            'DOCUMENT_CLOSE_INVALID', 'DOCUMENT_CLOSED', 'DOCUMENT_DELETED' => SyncConflictType::DocumentClosed,
            default => null,
        };

        if ($type === null) {
            return;
        }

        $documentId = ($operation['entity'] ?? null) === 'document'
            ? (string) $operation['entity_id']
            : null;

        $this->conflicts->record(
            $type,
            [
                'error_code' => $exception->errorCode,
                'message' => $exception->getMessage(),
            ],
            (string) ($operation['entity'] ?? 'unknown'),
            (string) ($operation['entity_id'] ?? ''),
            $documentId,
        );
    }

    /**
     * @param  array<string, mixed>  $operation
     * @param  array<string, mixed>  $extra
     * @return array<string, mixed>
     */
    private function persistFailure(
        array $operation,
        User $user,
        Device $device,
        SyncOperationStatus $status,
        string $errorCode,
        string $message,
        array $extra = [],
    ): array {
        $result = [
            'status' => $status->value,
            'revision' => 0,
            'error_code' => $errorCode,
            'message' => $message,
        ] + $extra;

        SyncOperation::query()->create([
            'op_id' => (string) $operation['op_id'],
            'device_id' => $device->id,
            'user_id' => $user->id,
            'entity_type' => (string) $operation['entity'],
            'entity_id' => (string) $operation['entity_id'],
            'action' => (string) $operation['action'],
            'client_updated_at' => $operation['client_updated_at'] ?? null,
            'payload_hash' => PayloadHash::make((array) ($operation['payload'] ?? [])),
            'status' => $status->value,
            'result_revision' => null,
            'error_code' => $errorCode,
            'result_json' => $result,
            'received_at' => now(),
            'applied_at' => now(),
        ]);

        return ['op_id' => (string) $operation['op_id']] + $result;
    }
}
