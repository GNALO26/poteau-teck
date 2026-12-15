<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Requests\Api\V1\LoginRequest;
use App\Http\Requests\Api\V1\ResetCodesRequest;
use App\Http\Requests\Api\V1\UpdateCodesRequest;
use App\Models\Device;
use App\Models\PersonalAccessToken;
use App\Models\User;
use App\Services\Auth\AuthService;
use App\Services\Sync\RevisionService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;

class AuthController
{
    public function __construct(
        private readonly AuthService $auth,
        private readonly RevisionService $revisions,
    ) {}

    public function login(LoginRequest $request): JsonResponse
    {
        $payload = $this->auth->login(
            (string) $request->validated('code'),
            $request->validated('device'),
        );

        return response()->json($payload);
    }

    public function logout(Request $request): Response
    {
        $token = $request->user()?->currentAccessToken();

        if ($token instanceof PersonalAccessToken) {
            $token->delete();
        }

        return response()->noContent();
    }

    public function me(Request $request): JsonResponse
    {
        /** @var Device $device */
        $device = $request->attributes->get('device');
        /** @var User $user */
        $user = $request->user();

        return response()->json([
            'user' => [
                'id' => $user->id,
                'name' => $user->name,
                'role' => $user->role->value,
                'must_change_code' => (bool) $user->must_change_code,
            ],
            'device' => [
                'id' => $device->id,
                'name' => $device->name,
                'platform' => $device->platform,
                'app_version' => $device->app_version,
            ],
            'code_policy' => $this->auth->codePolicy(),
            'bootstrap_required' => $this->auth->bootstrapRequired(),
            'server_revision' => $this->revisions->current(),
            'server_time' => now()->toIso8601String(),
        ]);
    }

    public function credentials(): JsonResponse
    {
        return response()->json($this->auth->credentialsPayload());
    }

    public function updateCodes(UpdateCodesRequest $request): JsonResponse
    {
        $payload = $this->auth->changeCode(
            $request->user(),
            (string) $request->validated('current_code'),
            $request->validated('target_role'),
            $request->validated('target_user_id'),
            (string) $request->validated('new_code'),
        );

        return response()->json($payload);
    }

    public function resetCodes(ResetCodesRequest $request): JsonResponse
    {
        $payload = $this->auth->resetCode(
            $request->user(),
            (string) $request->validated('current_code'),
            $request->validated('target_role'),
            $request->validated('target_user_id'),
        );

        return response()->json($payload);
    }

    public function devices(Request $request): JsonResponse
    {
        $this->assertOwner($request);

        $devices = Device::query()
            ->with('lastUser')
            ->orderByDesc('last_seen_at')
            ->get()
            ->map(fn (Device $device): array => [
                'id' => $device->id,
                'name' => $device->name,
                'platform' => $device->platform,
                'app_version' => $device->app_version,
                'last_user' => $device->lastUser?->name,
                'last_seen_at' => $device->last_seen_at?->toIso8601String(),
                'revoked_at' => $device->revoked_at?->toIso8601String(),
            ])
            ->values()
            ->all();

        return response()->json(['devices' => $devices]);
    }

    public function destroyDevice(Request $request, string $id): Response
    {
        $this->assertOwner($request);

        $device = Device::query()->findOrFail($id);
        $device->forceFill(['revoked_at' => now()])->save();

        PersonalAccessToken::query()->where('device_id', $device->id)->delete();

        return response()->noContent();
    }

    private function assertOwner(Request $request): void
    {
        if (! $request->user()?->isOwner()) {
            abort(403, 'Action réservée au propriétaire.');
        }
    }
}
