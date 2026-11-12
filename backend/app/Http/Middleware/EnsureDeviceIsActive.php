<?php

namespace App\Http\Middleware;

use App\Models\Device;
use Closure;
use Illuminate\Http\Request;
use Laravel\Sanctum\PersonalAccessToken;
use Symfony\Component\HttpFoundation\Response;

class EnsureDeviceIsActive
{
    public function handle(Request $request, Closure $next): Response
    {
        $token = $request->user()?->currentAccessToken();

        if (! $token instanceof PersonalAccessToken || $token->device_id === null) {
            abort(401, 'Appareil non reconnu.');
        }

        $header = $request->header('X-Device-Id');

        if (! is_string($header) || ! hash_equals((string) $token->device_id, $header)) {
            abort(401, 'Appareil non reconnu.');
        }

        $device = Device::query()->find($token->device_id);

        if ($device === null || $device->isRevoked()) {
            abort(401, 'Appareil révoqué. Reconnectez-vous.');
        }

        $device->forceFill(['last_seen_at' => now()])->saveQuietly();

        $request->attributes->set('device', $device);

        return $next($request);
    }
}
