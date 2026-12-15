<?php

namespace App\Services;

use App\Enums\DocumentType;
use App\Models\Device;
use App\Models\Document;
use App\Models\NumberRange;
use App\Models\NumberSequence;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

final class NumberRangeService
{
    public function allocate(
        Device $device,
        DocumentType $type,
        ?string $requestId = null,
    ): NumberRange {
        $requestId ??= (string) Str::uuid();
        $size = (int) config('poteau.number_range_size');

        return DB::transaction(function () use ($device, $type, $requestId, $size): NumberRange {
            $existing = NumberRange::query()
                ->where('request_id', $requestId)
                ->first();

            if ($existing !== null) {
                return $existing;
            }

            $sequence = NumberSequence::query()
                ->whereKey($type->value)
                ->first();

            $maxDocumentNumber = (int) (Document::query()
                ->where('type', $type->value)
                ->max('number_value') ?? 0);

            if ($sequence === null) {
                $sequence = NumberSequence::query()->create([
                    'document_type' => $type->value,
                    'prefix' => $type->prefix(),
                    'last_allocated' => $maxDocumentNumber,
                ]);
            }

            $start = max((int) $sequence->last_allocated, $maxDocumentNumber) + 1;
            $end = $start + $size - 1;

            NumberSequence::query()
                ->whereKey($type->value)
                ->update(['last_allocated' => $end, 'updated_at' => now()]);

            return NumberRange::query()->create([
                'id' => (string) Str::uuid(),
                'request_id' => $requestId,
                'document_type' => $type->value,
                'prefix' => $type->prefix(),
                'start_number' => $start,
                'end_number' => $end,
                'device_id' => $device->id,
                'status' => 'active',
                'allocated_at' => now(),
            ]);
        }, 5);
    }

    /**
     * @return Collection<int, NumberRange>
     */
    public function forDevice(Device $device): Collection
    {
        return NumberRange::query()
            ->where('device_id', $device->id)
            ->orderBy('document_type')
            ->orderBy('start_number')
            ->get();
    }

    public function findForNumber(
        Device $device,
        DocumentType $type,
        int $number,
    ): ?NumberRange {
        return NumberRange::query()
            ->where('device_id', $device->id)
            ->where('document_type', $type->value)
            ->where('start_number', '<=', $number)
            ->where('end_number', '>=', $number)
            ->first();
    }
}
