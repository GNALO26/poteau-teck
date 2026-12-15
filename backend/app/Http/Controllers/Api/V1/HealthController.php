<?php

namespace App\Http\Controllers\Api\V1;

use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Throwable;

class HealthController
{
    public function index(): JsonResponse
    {
        $database = false;
        $cache = false;

        try {
            DB::connection()->getDatabase()->command(['ping' => 1]);
            $database = true;
        } catch (Throwable) {
            $database = false;
        }

        try {
            Cache::put('health_check', 'ok', 10);
            $cache = Cache::get('health_check') === 'ok';
        } catch (Throwable) {
            $cache = false;
        }

        $healthy = $database && $cache;

        return response()->json([
            'status' => $healthy ? 'ok' : 'degraded',
            'database' => $database ? 'ok' : 'error',
            'cache' => $cache ? 'ok' : 'error',
            'time' => now()->toIso8601String(),
        ], $healthy ? 200 : 503);
    }
}
