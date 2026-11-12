<?php

namespace App\Http\Controllers\Api\V1;

use App\Enums\DocumentType;
use App\Models\Device;
use App\Models\NumberRange;
use App\Services\NumberRangeService;
use App\Support\WireFormat;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class NumberRangeController
{
    public function __construct(private readonly NumberRangeService $numbers)
    {
    }

    public function index(Request $request): JsonResponse
    {
        if (! $request->user()?->isOwner()) {
            abort(403, 'Action réservée au propriétaire.');
        }

        $ranges = NumberRange::query()
            ->orderBy('document_type')
            ->orderBy('start_number')
            ->get()
            ->map(fn (NumberRange $range): array => WireFormat::numberRange($range))
            ->values()
            ->all();

        return response()->json(['number_ranges' => $ranges]);
    }

    public function allocate(Request $request): JsonResponse
    {
        /** @var Device $device */
        $device = $request->attributes->get('device');

        $validated = $request->validate([
            'document_type' => ['required', 'in:invoice,quote'],
            'request_id' => ['nullable', 'uuid'],
        ]);

        $range = $this->numbers->allocate(
            $device,
            DocumentType::from($validated['document_type']),
            $validated['request_id'] ?? null,
        );

        return response()->json(['number_range' => WireFormat::numberRange($range)]);
    }
}
