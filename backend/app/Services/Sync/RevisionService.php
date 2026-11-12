<?php

namespace App\Services\Sync;

use App\Enums\RevisionChangeKind;
use App\Models\Revision;

final class RevisionService
{
    public function next(
        string $entityType,
        string $entityId,
        ?string $operationId,
        RevisionChangeKind $kind,
    ): int {
        return (int) Revision::query()->create([
            'entity_type' => $entityType,
            'entity_id' => $entityId,
            'operation_id' => $operationId,
            'change_kind' => $kind->value,
            'changed_at' => now(),
        ])->id;
    }

    public function current(): int
    {
        return (int) Revision::query()->max('id');
    }
}
