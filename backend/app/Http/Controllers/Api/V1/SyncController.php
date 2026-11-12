<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Requests\Api\V1\SyncPushRequest;
use App\Models\Device;
use App\Models\Document;
use App\Models\SyncConflict;
use App\Services\Auth\AuthService;
use App\Services\NumberRangeService;
use App\Services\Sync\PullService;
use App\Services\Sync\PushService;
use App\Services\Sync\RevisionService;
use App\Support\WireFormat;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class SyncController
{
    public function __construct(
        private readonly PushService $push,
        private readonly PullService $pull,
        private readonly RevisionService $revisions,
        private readonly AuthService $auth,
        private readonly NumberRangeService $numbers,
    ) {
    }

    public function push(SyncPushRequest $request): JsonResponse
    {
        /** @var Device $device */
        $device = $request->attributes->get('device');

        if ((string) $request->validated('device_id') !== $device->id) {
            abort(403, 'Appareil incorrect.');
        }

        return response()->json(
            $this->push->push($request->validated(), $request->user(), $device)
        );
    }

    public function pull(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'cursor' => ['nullable', 'integer', 'min:0'],
            'limit' => ['nullable', 'integer', 'min:1', 'max:'.config('poteau.pull_max_limit')],
        ]);

        return response()->json($this->pull->pull(
            $request->user(),
            (int) ($validated['cursor'] ?? 0),
            (int) ($validated['limit'] ?? config('poteau.pull_default_limit')),
        ));
    }

    public function state(Request $request): JsonResponse
    {
        /** @var Device $device */
        $device = $request->attributes->get('device');

        return response()->json([
            'server_revision' => $this->revisions->current(),
            'bootstrap_required' => $this->auth->bootstrapRequired(),
            'open_conflicts' => SyncConflict::query()->whereNull('resolved_at')->count(),
            'number_ranges' => $this->numbers->forDevice($device)
                ->map(fn ($range): array => WireFormat::numberRange($range))
                ->values()
                ->all(),
            'server_time' => now()->toIso8601String(),
        ]);
    }

    public function preflight(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'numbers' => ['required', 'array', 'max:1000'],
            'numbers.*.type' => ['required', 'in:invoice,quote'],
            'numbers.*.number' => ['required', 'string', 'max:50'],
        ]);

        $duplicates = [];

        foreach ($validated['numbers'] as $entry) {
            if (Document::query()
                ->where('type', $entry['type'])
                ->where('number', $entry['number'])
                ->exists()) {
                $duplicates[] = $entry;
            }
        }

        return response()->json([
            'duplicates' => $duplicates,
            'server_revision' => $this->revisions->current(),
        ]);
    }
}
