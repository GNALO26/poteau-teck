<?php

namespace App\Http\Controllers\Api\V1;

use App\Models\SyncConflict;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;

class ConflictController
{
    public function index(Request $request): JsonResponse
    {
        Gate::authorize('manage-conflicts');

        $perPage = min(max((int) $request->input('per_page', 50), 1), 100);

        $query = SyncConflict::query()->with('document');

        if ($request->has('resolved')) {
            $request->boolean('resolved')
                ? $query->whereNotNull('resolved_at')
                : $query->whereNull('resolved_at');
        } else {
            $query->whereNull('resolved_at');
        }

        if ($request->filled('type')) {
            $query->where('type', $request->input('type'));
        }

        if ($request->filled('document_id')) {
            $query->where('document_id', $request->input('document_id'));
        }

        $paginator = $query->orderByDesc('detected_at')->paginate($perPage);

        return ApiResponse::paginated(
            $paginator,
            fn (SyncConflict $conflict): array => [
                'id' => $conflict->id,
                'type' => $conflict->type->value,
                'entity_type' => $conflict->entity_type,
                'entity_id' => $conflict->entity_id,
                'document_id' => $conflict->document_id,
                'document_number' => $conflict->document?->number,
                'details' => $conflict->details,
                'detected_at' => $conflict->detected_at?->toIso8601String(),
                'resolved_at' => $conflict->resolved_at?->toIso8601String(),
                'resolved_by' => $conflict->resolved_by,
                'resolution_note' => $conflict->resolution_note,
            ],
        );
    }

    public function resolve(Request $request, string $conflict): JsonResponse
    {
        Gate::authorize('manage-conflicts');

        $validated = $request->validate([
            'resolution_note' => ['nullable', 'string', 'max:2000'],
        ]);

        $model = SyncConflict::query()->findOrFail($conflict);

        $model->forceFill([
            'resolved_at' => now(),
            'resolved_by' => $request->user()->id,
            'resolution_note' => $validated['resolution_note'] ?? null,
        ])->save();

        return response()->json(['conflict' => $model]);
    }
}
