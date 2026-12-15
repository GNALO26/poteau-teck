<?php

namespace App\Services\Sync;

use App\Enums\RevisionChangeKind;
use App\Models\Revision;
use Illuminate\Support\Facades\DB;

final class RevisionService
{
    public function next(
        string $entityType,
        string $entityId,
        ?string $operationId,
        RevisionChangeKind $kind,
    ): int {
        $revision = $this->incrementCounter();

        Revision::query()->create([
            'revision' => $revision,
            'entity_type' => $entityType,
            'entity_id' => $entityId,
            'operation_id' => $operationId,
            'change_kind' => $kind->value,
            'changed_at' => now(),
        ]);

        return $revision;
    }

    public function current(): int
    {
        $value = DB::table('counters')->where('_id', 'revisions')->value('seq');

        if ($value !== null) {
            return (int) $value;
        }

        return (int) Revision::query()->max('revision');
    }

    private function incrementCounter(): int
    {
        if (! DB::table('counters')->where('_id', 'revisions')->exists()) {
            DB::table('counters')->insert(['_id' => 'revisions', 'seq' => 0]);
        }

        DB::table('counters')
            ->where('_id', 'revisions')
            ->increment('seq');

        return (int) DB::table('counters')->where('_id', 'revisions')->value('seq');
    }
}
