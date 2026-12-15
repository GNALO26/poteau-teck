<?php

namespace App\Services\Sync;

use App\Models\AuditEntry;
use App\Models\Client;
use App\Models\CompanySettings;
use App\Models\Document;
use App\Models\Material;
use App\Models\Note;
use App\Models\Revision;
use App\Models\StockMovement;
use App\Models\User;
use App\Support\WireFormat;

final class PullService
{
    /**
     * @return array<string, mixed>
     */
    public function pull(User $user, int $cursor, int $limit): array
    {
        $limit = max(1, min($limit, (int) config('poteau.pull_max_limit')));

        $revisions = Revision::query()
            ->where('revision', '>', $cursor)
            ->orderBy('revision')
            ->limit($limit + 1)
            ->get();

        $hasMore = $revisions->count() > $limit;
        $page = $revisions->take($limit)->values();
        $nextCursor = $page->isNotEmpty()
            ? (int) $page->last()->revision
            : $cursor;

        $changes = [];

        foreach ($page as $revision) {
            if ($revision->entity_type === 'audit_entry' && ! $user->isOwner()) {
                continue;
            }

            $change = $this->changeFor($revision);

            if ($change !== null) {
                $changes[] = $change;
            }
        }

        return [
            'cursor' => $nextCursor,
            'has_more' => $hasMore,
            'changes' => $changes,
            'server_time' => now()->toIso8601String(),
        ];
    }

    /**
     * @return array<string, mixed>|null
     */
    private function changeFor(Revision $revision): ?array
    {
        $entity = $revision->entity_type;
        $id = $revision->entity_id;

        $base = [
            'revision' => (int) $revision->revision,
            'entity' => $entity,
            'id' => $id,
        ];

        if ($entity === 'settings') {
            $settings = CompanySettings::current();

            return $base + [
                'deleted' => false,
                'data' => WireFormat::companySettings($settings),
            ];
        }

        if ($entity === 'material') {
            $material = Material::query()->find($id);

            return $base + [
                'deleted' => $material === null || $material->deleted_at !== null,
                'data' => $material !== null && $material->deleted_at === null
                    ? WireFormat::material($material)
                    : null,
            ];
        }

        if ($entity === 'client') {
            $client = Client::query()->find($id);

            return $base + [
                'deleted' => $client === null || $client->deleted_at !== null,
                'data' => $client !== null && $client->deleted_at === null
                    ? WireFormat::client($client)
                    : null,
            ];
        }

        if ($entity === 'note') {
            $note = Note::query()->find($id);

            return $base + [
                'deleted' => $note === null || $note->deleted_at !== null,
                'data' => $note !== null && $note->deleted_at === null
                    ? WireFormat::note($note)
                    : null,
            ];
        }

        if ($entity === 'document') {
            $document = Document::query()
                ->with(['lines.returns', 'contacts', 'payments', 'returns'])
                ->find($id);

            return $base + [
                'deleted' => $document === null || $document->is_deleted,
                'data' => $document !== null ? WireFormat::document($document) : null,
            ];
        }

        if ($entity === 'audit_entry') {
            $entry = AuditEntry::query()->find($id);

            return $entry === null
                ? null
                : $base + ['deleted' => false, 'data' => WireFormat::auditEntry($entry)];
        }

        if ($entity === 'stock_movement') {
            $movement = StockMovement::query()->find($id);

            return $movement === null
                ? null
                : $base + ['deleted' => false, 'data' => WireFormat::stockMovement($movement)];
        }

        if ($entity === 'user_codes') {
            $userRow = User::query()->find($id);

            return $userRow === null
                ? null
                : $base + ['deleted' => false, 'data' => WireFormat::userCodes($userRow)];
        }

        return null;
    }
}
