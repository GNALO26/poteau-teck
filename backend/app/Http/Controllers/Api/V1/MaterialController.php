<?php

namespace App\Http\Controllers\Api\V1;

use App\Models\Material;
use App\Support\ApiResponse;
use App\Support\WireFormat;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;

class MaterialController
{
    public function index(Request $request): JsonResponse
    {
        Gate::authorize('viewAny', Material::class);

        $perPage = min(max((int) $request->input('per_page', 50), 1), 100);
        $search = trim((string) $request->input('search', ''));

        $query = Material::query()->whereNull('deleted_at');

        if (! $request->boolean('include_inactive')) {
            $query->where('is_active', true);
        }

        if ($search !== '') {
            $query->where(function ($query) use ($search): void {
                $query->where('name', 'ilike', '%'.$search.'%')
                    ->orWhere('detail', 'ilike', '%'.$search.'%');
            });
        }

        $paginator = $query->orderBy('name')->paginate($perPage);

        return ApiResponse::paginated(
            $paginator,
            fn (Material $material): array => WireFormat::material($material),
        );
    }

    public function show(string $material): JsonResponse
    {
        $model = Material::query()->whereNull('deleted_at')->findOrFail($material);
        Gate::authorize('view', $model);

        return response()->json(['material' => WireFormat::material($model)]);
    }
}
