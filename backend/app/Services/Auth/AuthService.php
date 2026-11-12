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
use App\Models\User;
use App\Services\Sync\RevisionService;
use App\Support\CodeHasher;
use App\Support\WireFormat;
use Illuminate\Validation\ValidationException;
use Laravel\Sanctum\PersonalAccessToken;

final class AuthService
{
    public function __construct(private readonly RevisionService $revisions)
    {
    }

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
        string $targetRole,
        string $newCode,
    ): array {
        $this->assertOwner($actor);
        $this->assertCurrentCode($actor, $currentCode);

        $target = User::query()
            ->where('role', $targetRole)
            ->where('is_active', true)
            ->firstOrFail();

        $this->assertCodeIsAvailable($newCode, $target);
        $this->assertCodeFormat($newCode);

        $credentials = CodeHasher::credentials($newCode);

        $target->forceFill([
            'code_hash' => $credentials['code_hash'],
            'offline_salt' => $credentials['offline_salt'],
            'offline_hash' => $credentials['offline_hash'],
            'code_version' => (int) $target->code_version + 1,
            'must_change_code' => false,
        ])->save();

        $revision = $this->revisions->next(
            'user_codes',
            $target->id,
            null,
            RevisionChangeKind::Upsert,
        );

        $target->forceFill(['server_revision' => $revision])->save();

        return $this->credentialsPayload();
    }

    /**
     * @return array<string, mixed>
     */
    public function resetCode(User $actor, string $currentCode, string $targetRole): array
    {
        $this->assertOwner($actor);
        $this->assertCurrentCode($actor, $currentCode);

        if (! config('poteau.allow_code_reset')) {
            abort(403, 'La réinitialisation des codes est désactivée.');
        }

        if ($targetRole === 'all') {
            $ownerCode = (string) config('poteau.default_owner_code');
            $employeeCode = (string) config('poteau.default_employee_code');

            if ($ownerCode === $employeeCode) {
                throw ValidationException::withMessages([
                    'target_role' => 'Les codes par défaut doivent être différents.',
                ]);
            }

            $targets = User::query()
                ->whereIn('role', [UserRole::Owner->value, UserRole::Employee->value])
                ->where('is_active', true)
                ->get();

            foreach ($targets as $target) {
                $code = $target->role === UserRole::Owner
                    ? $ownerCode
                    : $employeeCode;

                $credentials = CodeHasher::credentials($code);

                $target->forceFill([
                    'code_hash' => $credentials['code_hash'],
                    'offline_salt' => $credentials['offline_salt'],
                    'offline_hash' => $credentials['offline_hash'],
                    'code_version' => (int) $target->code_version + 1,
                    'must_change_code' => true,
                ])->save();

                $revision = $this->revisions->next(
                    'user_codes',
                    $target->id,
                    null,
                    RevisionChangeKind::Upsert,
                );

                $target->forceFill(['server_revision' => $revision])->save();
            }

            return $this->credentialsPayload();
        }

        $target = User::query()
            ->where('role', $targetRole)
            ->where('is_active', true)
            ->firstOrFail();

        $defaultCode = $targetRole === UserRole::Owner->value
            ? (string) config('poteau.default_owner_code')
            : (string) config('poteau.default_employee_code');

        $this->assertCodeIsAvailable($defaultCode, $target);

        $credentials = CodeHasher::credentials($defaultCode);

        $target->forceFill([
            'code_hash' => $credentials['code_hash'],
            'offline_salt' => $credentials['offline_salt'],
            'offline_hash' => $credentials['offline_hash'],
            'code_version' => (int) $target->code_version + 1,
            'must_change_code' => true,
        ])->save();

        $revision = $this->revisions->next(
            'user_codes',
            $target->id,
            null,
            RevisionChangeKind::Upsert,
        );

        $target->forceFill(['server_revision' => $revision])->save();

        return $this->credentialsPayload();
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

    private function assertOwner(User $user): void
    {
        if (! $user->isOwner()) {
            abort(403, 'Action réservée au propriétaire.');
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

    private function assertCodeIsAvailable(string $code, User $target): void
    {
        $others = User::query()
            ->where('is_active', true)
            ->where('id', '!=', $target->id)
            ->get();

        foreach ($others as $other) {
            if (CodeHasher::verifyOnline($code, $other->code_hash)) {
                throw ValidationException::withMessages([
                    'new_code' => 'Ce code est déjà utilisé par un autre rôle.',
                ]);
            }
        }
    }

    private function assertCodeFormat(string $code): void
    {
        $min = (int) config('poteau.code_min_length');
        $max = (int) config('poteau.code_max_length');

        if (! preg_match('/^\d{'.$min.','.$max.'}$/', $code)) {
            throw ValidationException::withMessages([
                'new_code' => 'Le code doit contenir entre '.$min.' et '.$max.' chiffres.',
            ]);
        }
    }
}
