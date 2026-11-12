<?php

namespace App\Http\Controllers\Api\V1;

use App\Services\BilanService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;

class BilanController
{
    public function __construct(private readonly BilanService $bilans)
    {
    }

    public function index(Request $request): JsonResponse
    {
        Gate::authorize('view-bilans');

        $validated = $request->validate([
            'from' => ['required', 'date'],
            'to' => ['required', 'date', 'after_or_equal:from'],
        ]);

        return response()->json(
            $this->bilans->compute($validated['from'], $validated['to'])
        );
    }
}
