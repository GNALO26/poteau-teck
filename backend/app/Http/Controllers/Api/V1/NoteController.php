<?php

namespace App\Http\Controllers\Api\V1;

use App\Models\Note;
use App\Support\ApiResponse;
use App\Support\WireFormat;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;

class NoteController
{
    public function index(Request $request): JsonResponse
    {
        Gate::authorize('viewAny', Note::class);

        $perPage = min(max((int) $request->input('per_page', 50), 1), 100);

        $paginator = Note::query()
            ->whereNull('deleted_at')
            ->orderByDesc('note_created_at')
            ->paginate($perPage);

        return ApiResponse::paginated(
            $paginator,
            fn (Note $note): array => WireFormat::note($note),
        );
    }

    public function show(string $note): JsonResponse
    {
        $model = Note::query()->whereNull('deleted_at')->findOrFail($note);
        Gate::authorize('view', $model);

        return response()->json(['note' => WireFormat::note($model)]);
    }
}
