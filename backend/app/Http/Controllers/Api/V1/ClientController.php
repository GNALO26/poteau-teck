<?php

namespace App\Http\Controllers\Api\V1;

use App\Models\Client;
use App\Support\ApiResponse;
use App\Support\WireFormat;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;

class ClientController
{
    public function index(Request $request): JsonResponse
    {
        Gate::authorize('viewAny', Client::class);

        $perPage = min(max((int) $request->input('per_page', 50), 1), 100);
        $search = trim((string) $request->input('search', ''));

        $query = Client::query()->whereNull('deleted_at');

        if ($search !== '') {
            $query->where(function ($query) use ($search): void {
                $query->where('name', 'ilike', '%'.$search.'%')
                    ->orWhere('phone', 'ilike', '%'.$search.'%')
                    ->orWhere('whatsapp', 'ilike', '%'.$search.'%');
            });
        }

        $paginator = $query->orderBy('name')->paginate($perPage);

        return ApiResponse::paginated(
            $paginator,
            fn (Client $client): array => WireFormat::client($client),
        );
    }

    public function show(string $client): JsonResponse
    {
        $model = Client::query()->whereNull('deleted_at')->findOrFail($client);
        Gate::authorize('view', $model);

        return response()->json(['client' => WireFormat::client($model)]);
    }
}
