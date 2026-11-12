<?php

namespace App\Http\Controllers\Api\V1;

use App\Models\Material;
use App\Services\StockService;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\Gate;

class StockController
{
    public function __construct(private readonly StockService $stock)
    {
    }

    public function index(): JsonResponse
    {
        Gate::authorize('viewAny', Material::class);

        return response()->json([
            'levels' => $this->stock->levels(),
        ]);
    }
}
