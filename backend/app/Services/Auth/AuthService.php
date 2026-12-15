<?php

namespace App\Services\Auth;

use App\Enums\RevisionChangeKind;
use App\Enums\UserRole;
use App\Models\Client;
use App\Models\CompanySettings;
use App\Models\Device;
use App\Models\Document;
use App\Models\Material;
use App\Models\NumberRange;
use App\Models\PersonalAccessToken;
use App\Models\User;
use App\Services\Sync\RevisionService;
use App\Support\CodeHasher;
use App\Support\WireFormat;
use Illuminate\Validation\ValidationException;

final class AuthService
{
    public function __construct(private readonly RevisionService $revisions) {}

    /**
     * @param  array{id: string, name?: ?string, platform?: ?string, app_version?: ?string}  $deviceData
     * @return array<string, mixed>
     */
    public function login(string $code, array $deviceData): array
    {
        $users = User::query()->where('is_active', true)->get();

        $user = $users->first(
            fn (User $candidate): bool => CodeHasher::verifyOnline($code, $candidate->code_hash)
        );

        if ($user === null) {
            throw ValidationException::withMessages([
                'code' => 'Code incorrect.',
            ]);
        }

        $device = Device::query()->updateOrCreate(
            ['id' => $deviceData['id']],
            [
                'name' => $deviceData['name'] ?? null,
                'platform' => $deviceData['platform'] ?? null,
                'app_version' => $deviceData['app_version'] ?? null,
                'last_user_id' => $user->id,
                'last_seen_at' => now(),
                'revoked_at' => null,
            ],
        );

        PersonalAccessToken::query()->where('device_id', $device->id)->delete();

        $expirationMinutes = config('poteau.token_expiration_minutes');
        $expiresAt = $expirationMinutes !== null
            ? now()->addMinutes((int) $expirationMinutes)
            : null;

        $newToken = $user->createToken(
            'device:'.$device->id,
            ['*'],
            $expiresAt,
        );

        $newToken->accessToken->forceFill(['device_id' => $device->id])->save();

        $user->forceFill(['last_login_at' => now()])->save();

        return [
            'token' => $newToken->plainTextToken,
            'token_expires_at' => $expiresAt?->toIso8601String(),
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
            'settings' => WireFormat::companySettings(CompanySettings::current()),
            'offline_codes' => $this->offlineCodes(),
            'code_policy' => $this->codePolicy(),
            'number_ranges' => NumberRange::query()
                ->where('device_id', $device->id)
                ->orderBy('document_type')
                ->get()
                ->map(fn (NumberRange $range): array => WireFormat::numberRange($range))
                ->values()
                ->all(),
            'bootstrap_required' => $this->bootstrapRequired(),
            'server_revision' => $this->revisions->current(),
            'server_time' => now()->toIso8601String(),
        ];
    }

    /**
     * @return array<string, mixed>
     */
    public function changeCode(
        User $actor,
        string $currentCode,
        ?string $targetRole,
        ?string $targetUserId,
        string $newCode,
    ): array {
        $this->assertOwner($actor);
        $this->assertCurrentCode($actor, $currentCode);
        $target = $this->resolveTarget($targetRole, $targetUserId);

        return $this->changeTargetCode($actor, $target, $newCode);
    }

    /**
     * @return array<string, mixed>
     */
    public function changeEmployeeCode(
        User $actor,
        User $target,
        string $currentCode,
        string $newCode,
    ): array {
        $this->assertOwner($actor);
        $this->assertCurrentCode($actor, $currentCode);
        $this->assertEmployee($target);

        return $this->changeTargetCode($actor, $target, $newCode);
    }

    /**
     * @return array<string, mixed>
     */
    public function resetCode(
        User $actor,
        string $currentCode,
        ?string $targetRole,
        ?string $targetUserId,
    ): array {
        $this->assertOwner($actor);
        $this->assertCurrentCode($actor, $currentCode);

        if (! config('poteau.allow_code_reset')) {
            abort(403, 'La réinitialisation des codes est désactivée.');
        }

        if ($targetRole === 'all' && ($targetUserId === null || $targetUserId === '')) {
            return $this->resetAllCodes($actor);
        }

        $target = $this->resolveTarget($targetRole, $targetUserId);
        $defaultCode = $target->role === UserRole::Owner
            ? (string) config('poteau.default_owner_code')
            : (string) config('poteau.default_employee_code');

        $this->assertCodeIsAvailable($defaultCode, $target);

        $this->applyCode($target, $defaultCode, true);
        $this->revokeTokensFor($target, $actor);

        return $this->credentialsPayload();
    }

    public function createEmployee(User $actor, string $name, string $code): User
    {
        $this->assertOwner($actor);

        $name = trim($name);

        if ($name === '') {
            throw ValidationException::withMessages([
                'name' => 'Le nom de l\'employé est obligatoire.',
            ]);
        }

        $this->assertCodeFormat($code, 'code');
        $this->assertCodeIsAvailable($code, null, 'code');

        $credentials = CodeHasher::credentials($code);

        $user = User::query()->create([
            'name' => $name,
            'role' => UserRole::Employee,
            'code_hash' => $credentials['code_hash'],
            'offline_salt' => $credentials['offline_salt'],
            'offline_hash' => $credentials['offline_hash'],
            'code_version' => 1,
            'must_change_code' => false,
            'is_active' => true,
        ]);

        $revision = $this->revisions->next(
            'user_codes',
            $user->id,
            null,
            RevisionChangeKind::Upsert,
        );

        $user->forceFill(['server_revision' => $revision])->save();

        return $user->refresh();
    }

    /**
     * @param  array{name?: ?string, is_active?: ?bool}  $attributes
     */
    public function updateEmployee(User $actor, User $target, array $attributes): User
    {
        $this->assertOwner($actor);
        $this->assertEmployee($target);

        $changes = [];

        if (array_key_exists('name', $attributes) && $attributes['name'] !== null) {
            $name = trim((string) $attributes['name']);

            if ($name === '') {
                throw ValidationException::withMessages([
                    'name' => 'Le nom de l\'employé est obligatoire.',
                ]);
            }

            if ($name !== $target->name) {
                $changes['name'] = $name;
            }
        }

        $deactivated = false;

        if (array_key_exists('is_active', $attributes) && $attributes['is_active'] !== null) {
            $isActive = (bool) $attributes['is_active'];

            if ($isActive !== (bool) $target->is_active) {
                $changes['is_active'] = $isActive;
                $deactivated = ! $isActive;
            }
        }

        if ($changes === []) {
            return $target;
        }

        $target->forceFill($changes)->save();

        if ($deactivated) {
            $this->revokeTokensFor($target, $actor);
        }

        $revision = $this->revisions->next(
            'user_codes',
            $target->id,
            null,
            RevisionChangeKind::Upsert,
        );

        $target->forceFill(['server_revision' => $revision])->save();

        return $target->refresh();
    }

    /**
     * @return array<string, mixed>
     */
    public function credentialsPayload(): array
    {
        return [
            'offline_codes' => $this->offlineCodes(),
            'code_policy' => $this->codePolicy(),
        ];
    }

    /**
     * @return array<int, array<string, mixed>>
     */
    public function offlineCodes(): array
    {
        return User::query()
            ->where('is_active', true)
            ->orderBy('role')
            ->get()
            ->map(fn (User $user): array => WireFormat::userCodes($user))
            ->values()
            ->all();
    }

    /**
     * @return array{min_length: int, max_length: int, must_change_code: bool}
     */
    public function codePolicy(): array
    {
        return [
            'min_length' => (int) config('poteau.code_min_length'),
            'max_length' => (int) config('poteau.code_max_length'),
            'must_change_code' => User::query()
                ->where('is_active', true)
                ->where('must_change_code', true)
                ->exists(),
        ];
    }

    public function bootstrapRequired(): bool
    {
        $settings = CompanySettings::current();

        return ! Document::query()->exists()
            && ! Material::query()->exists()
            && ! Client::query()->exists()
            && $settings->client_updated_at === null;
    }

    /**
     * @return array<string, mixed>
     */
    private function changeTargetCode(User $actor, User $target, string $newCode): array
    {
        $this->assertCodeFormat($newCode);
        $this->assertCodeIsAvailable($newCode, $target);

        $this->applyCode($target, $newCode, false);
        $this->revokeTokensFor($target, $actor);

        return $this->credentialsPayload();
    }

    /**
     * @return array<string, mixed>
     */
    private function resetAllCodes(User $actor): array
    {
        $ownerCode = (string) config('poteau.default_owner_code');
        $employeeCode = (string) config('poteau.default_employee_code');

        if ($ownerCode === $employeeCode) {
            throw ValidationException::withMessages([
                'target_role' => 'Les codes par défaut doivent être différents.',
            ]);
        }

        $employees = User::query()
            ->where('role', UserRole::Employee->value)
            ->where('is_active', true)
            ->get();

        if ($employees->count() > 1) {
            throw ValidationException::withMessages([
                'target_role' => 'Chaque employé possède un code personnel : réinitialisez chaque employé individuellement.',
            ]);
        }

        $targets = User::query()
            ->where('is_active', true)
            ->whereIn('role', [UserRole::Owner->value, UserRole::Employee->value])
            ->get();

        foreach ($targets as $target) {
            $code = $target->role === UserRole::Owner ? $ownerCode : $employeeCode;

            $this->applyCode($target, $code, true);
            $this->revokeTokensFor($target, $actor);
        }

        return $this->credentialsPayload();
    }

    private function applyCode(User $target, string $code, bool $mustChange): void
    {
        $credentials = CodeHasher::credentials($code);

        $target->forceFill([
            'code_hash' => $credentials['code_hash'],
            'offline_salt' => $credentials['offline_salt'],
            'offline_hash' => $credentials['offline_hash'],
            'code_version' => (int) $target->code_version + 1,
            'must_change_code' => $mustChange,
        ])->save();

        $revision = $this->revisions->next(
            'user_codes',
            $target->id,
            null,
            RevisionChangeKind::Upsert,
        );

        $target->forceFill(['server_revision' => $revision])->save();
    }

    private function resolveTarget(?string $targetRole, ?string $targetUserId): User
    {
        if ($targetUserId !== null && $targetUserId !== '') {
            $target = User::query()
                ->where('is_active', true)
                ->find($targetUserId);

            if ($target === null) {
                throw ValidationException::withMessages([
                    'target_user_id' => 'Utilisateur introuvable ou désactivé.',
                ]);
            }

            return $target;
        }

        if ($targetRole === UserRole::Owner->value || $targetRole === UserRole::Employee->value) {
            $targets = User::query()
                ->where('role', $targetRole)
                ->where('is_active', true)
                ->get();

            if ($targets->isEmpty()) {
                throw ValidationException::withMessages([
                    'target_role' => 'Aucun utilisateur actif pour ce rôle.',
                ]);
            }

            if ($targets->count() > 1) {
                throw ValidationException::withMessages([
                    'target_user_id' => 'Plusieurs employés existent : précisez l\'employé concerné.',
                ]);
            }

            return $targets->first();
        }

        throw ValidationException::withMessages([
            'target_user_id' => 'Utilisateur cible manquant.',
        ]);
    }

    private function revokeTokensFor(User $target, User $actor): void
    {
        if ($actor->is($target)) {
            return;
        }

        $target->tokens()->delete();
    }

    private function assertOwner(User $user): void
    {
        if (! $user->isOwner()) {
            abort(403, 'Action réservée au propriétaire.');
        }
    }

    private function assertEmployee(User $target): void
    {
        if (! $target->isEmployee()) {
            throw ValidationException::withMessages([
                'user' => 'Seuls les comptes employés peuvent être gérés ici.',
            ]);
        }
    }

    private function assertCurrentCode(User $user, string $currentCode): void
    {
        if (! CodeHasher::verifyOnline($currentCode, $user->code_hash)) {
            throw ValidationException::withMessages([
                'current_code' => 'Le code actuel est incorrect.',
            ]);
        }
    }

    private function assertCodeIsAvailable(
        string $code,
        ?User $target,
        string $field = 'new_code',
    ): void {
        $others = User::query()
            ->when($target !== null, fn ($query) => $query->where('id', '!=', $target->id))
            ->get();

        foreach ($others as $other) {
            if (CodeHasher::verifyOnline($code, $other->code_hash)) {
                throw ValidationException::withMessages([
                    $field => 'Ce code est déjà utilisé par un autre utilisateur.',
                ]);
            }
        }
    }

    private function assertCodeFormat(string $code, string $field = 'new_code'): void
    {
        $min = (int) config('poteau.code_min_length');
        $max = (int) config('poteau.code_max_length');

        if (! preg_match('/^\d{'.$min.','.$max.'}$/', $code)) {
            throw ValidationException::withMessages([
                $field => 'Le code doit contenir entre '.$min.' et '.$max.' chiffres.',
            ]);
        }
    }
}
