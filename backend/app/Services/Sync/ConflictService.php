<?php

namespace App\Services\Sync;

use App\Enums\SyncConflictType;
use App\Models\Document;
use App\Models\SyncConflict;

final class ConflictService
{
    /**
     * @param  array<string, mixed>  $details
     */
    public function record(
        SyncConflictType $type,
        array $details,
        string $entityType = 'document',
        ?string $entityId = null,
        ?string $documentId = null,
    ): SyncConflict {
        if ($documentId !== null && ! Document::query()->whereKey($documentId)->exists()) {
            $documentId = null;
        }

        return SyncConflict::query()->create([
            'entity_type' => $entityType,
            'entity_id' => $entityId,
            'document_id' => $documentId,
            'type' => $type->value,
            'details' => $details,
            'detected_at' => now(),
        ]);
    }
}
