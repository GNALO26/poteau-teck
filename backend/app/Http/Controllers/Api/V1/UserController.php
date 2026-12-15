<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Requests\Api\V1\StoreUserRequest;
use App\Http\Requests\Api\V1\UpdateUserCodeRequest;
use App\Http\Requests\Api\V1\UpdateUserRequest;
use App\Models\User;
use App\Services\Auth\AuthService;
use App\Support\WireFormat;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class UserController
{
    public function __construct(private readonly AuthService $auth) {}

    public function index(Request $request): JsonResponse
    {
        $this->assertOwner($request);

        $users = User::query()
            ->orderBy('role')
            ->orderBy('name')
            ->get()
            ->map(fn (User $user): array => WireFormat::userSummary($user))
            ->values()
            ->all();

        return response()->json(['users' => $users]);
    }

    public function store(StoreUserRequest $request): JsonResponse
    {
        $user = $this->auth->createEmployee(
            $request->user(),
            (string) $request->validated('name'),
            (string) $request->validated('code'),
        );

        return response()->json([
            'user' => WireFormat::userSummary($user),
        ] + $this->auth->credentialsPayload(), 201);
    }

    public function update(UpdateUserRequest $request, string $user): JsonResponse
    {
        $model = User::query()->findOrFail($user);

        $model = $this->auth->updateEmployee(
            $request->user(),
            $model,
            $request->validated(),
        );

        return response()->json([
            'user' => WireFormat::userSummary($model),
        ] + $this->auth->credentialsPayload());
    }

    public function updateCode(UpdateUserCodeRequest $request, string $user): JsonResponse
    {
        $model = User::query()->findOrFail($user);

        $this->auth->changeEmployeeCode(
            $request->user(),
            $model,
            (string) $request->validated('current_code'),
            (string) $request->validated('new_code'),
        );

        $model->refresh();

        return response()->json([
            'user' => WireFormat::userSummary($model),
        ] + $this->auth->credentialsPayload());
    }

    private function assertOwner(Request $request): void
    {
        if (! $request->user()?->isOwner()) {
            abort(403, 'Action réservée au propriétaire.');
        }
    }
}
