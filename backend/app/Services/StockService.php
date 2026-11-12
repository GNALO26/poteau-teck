<?php

namespace App\Services;

use App\Enums\DocumentType;
use App\Models\Document;
use App\Models\DocumentLine;
use App\Models\Material;
use DomainException;

final class StockService
{
    /**
     * @return array<int, array<string, mixed>>
     */
    public function levels(bool $includeDeletedDocuments = true): array
    {
        $materials = Material::query()
            ->whereNull('deleted_at')
            ->orderBy('name')
            ->get();

        [$sold, $rented] = $this->engagedByMaterial($includeDeletedDocuments);

        return $materials->map(function (Material $material) use ($sold, $rented): array {
            $soldQuantity = (int) ($sold[$material->id] ?? 0);
            $rentedQuantity = (int) ($rented[$material->id] ?? 0);
            $total = (int) $material->total_quantity;

            return [
                'material_id' => $material->id,
                'name' => $material->name,
                'detail' => $material->detail,
                'is_active' => (bool) $material->is_active,
                'total' => $total,
                'sold' => $soldQuantity,
                'rented' => $rentedQuantity,
                'engaged' => $soldQuantity + $rentedQuantity,
                'available' => max(0, $total - $soldQuantity - $rentedQuantity),
            ];
        })->values()->all();
    }

    public function rawAvailableFor(
        string $materialId,
        ?string $excludingDocumentId = null,
        bool $includeDeletedDocuments = true,
    ): int {
        $material = Material::query()->find($materialId);

        if ($material === null) {
            throw new DomainException('Matériel introuvable : '.$materialId.'.');
        }

        [$sold, $rented] = $this->engagedByMaterial(
            $includeDeletedDocuments,
            $excludingDocumentId,
        );

        return (int) $material->total_quantity
            - (int) ($sold[$materialId] ?? 0)
            - (int) ($rented[$materialId] ?? 0);
    }

    /**
     * @param  array<int, array<string, mixed>>  $lines
     * @return array<int, array<string, mixed>>
     */
    public function validateDocumentLines(
        array $lines,
        ?string $excludingDocumentId = null,
        bool $allowConflict = false,
    ): array {
        $materials = Material::query()
            ->whereIn('id', collect($lines)
                ->pluck('material_id')
                ->filter()
                ->unique()
                ->values()
                ->all())
            ->get()
            ->keyBy('id');

        $requested = [];

        foreach ($lines as $line) {
            $materialId = $line['material_id'] ?? null;

            if ($materialId === null) {
                continue;
            }

            $material = $materials->get($materialId);

            if ($material === null) {
                throw new DomainException('Matériel introuvable : '.$materialId.'.');
            }

            if ($material->deleted_at !== null) {
                throw new DomainException('Ce matériel a été retiré : '.$material->name.'.');
            }

            $requested[$materialId] ??= ['sold' => 0, 'rented' => 0];

            if ((bool) ($line['sold'] ?? false)) {
                $requested[$materialId]['sold'] += (int) ($line['quantity'] ?? 0);
            } else {
                $requested[$materialId]['rented'] += (int) ($line['quantity'] ?? 0);
            }
        }

        [$sold, $rented] = $this->engagedByMaterial(true, $excludingDocumentId);
        $warnings = [];

        foreach ($requested as $materialId => $quantities) {
            $material = $materials->get($materialId);
            $total = (int) $material->total_quantity;
            $available = $total
                - (int) ($sold[$materialId] ?? 0)
                - (int) ($rented[$materialId] ?? 0);
            $wanted = $quantities['sold'] + $quantities['rented'];

            if ($wanted <= $available) {
                continue;
            }

            $warning = [
                'code' => 'STOCK_INSUFFICIENT',
                'material_id' => $materialId,
                'material_name' => $material->name,
                'available' => max(0, $available),
                'requested' => $wanted,
                'message' => sprintf(
                    'Il ne reste que %d %s disponible(s) (demandé : %d).',
                    max(0, $available),
                    $material->name,
                    $wanted,
                ),
            ];

            if (! $allowConflict) {
                throw new DomainException($warning['message']);
            }

            $warnings[] = $warning;
        }

        return $warnings;
    }

    /**
     * @return array{0: array<string, int>, 1: array<string, int>}
     */
    private function engagedByMaterial(
        bool $includeDeletedDocuments = true,
        ?string $excludingDocumentId = null,
    ): array {
        $documents = Document::query()
            ->where('type', DocumentType::Invoice->value)
            ->when(! $includeDeletedDocuments, fn ($query) => $query->where('is_deleted', false))
            ->when($excludingDocumentId !== null, fn ($query) => $query->where('id', '!=', $excludingDocumentId))
            ->with(['lines.returns'])
            ->get();

        $sold = [];
        $rented = [];

        foreach ($documents as $document) {
            /** @var DocumentLine $line */
            foreach ($document->lines as $line) {
                if ($line->material_id === null) {
                    continue;
                }

                if ($line->sold) {
                    $sold[$line->material_id] = (int) ($sold[$line->material_id] ?? 0)
                        + (int) $line->quantity;

                    continue;
                }

                $rented[$line->material_id] = (int) ($rented[$line->material_id] ?? 0)
                    + $line->remainingQuantity();
            }
        }

        return [$sold, $rented];
    }
}
