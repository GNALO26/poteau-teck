<?php

namespace Database\Seeders;

use App\Enums\RevisionChangeKind;
use App\Enums\UserRole;
use App\Models\User;
use App\Services\Sync\RevisionService;
use App\Support\CodeHasher;
use Illuminate\Database\Seeder;
use RuntimeException;

class UserSeeder extends Seeder
{
    private const OWNER_ID = '00000000-0000-0000-0000-000000000101';

    private const EMPLOYEE_ID = '00000000-0000-0000-0000-000000000102';

    public function run(): void
    {
        $ownerCode = trim((string) config('poteau.seed_owner_code'));

        if ($ownerCode === '') {
            if (app()->environment('production')) {
                throw new RuntimeException(
                    'INITIAL_OWNER_CODE est obligatoire pour le premier seed en production.'
                );
            }

            $ownerCode = '1234';
        }

        $this->seedUser(
            self::OWNER_ID,
            UserRole::Owner,
            $ownerCode,
            trim((string) config('poteau.seed_owner_name')) ?: 'Armel',
        );

        $employeeCode = trim((string) config('poteau.seed_employee_code'));

        if ($employeeCode === '') {
            return;
        }

        $this->seedUser(
            self::EMPLOYEE_ID,
            UserRole::Employee,
            $employeeCode,
            trim((string) config('poteau.seed_employee_name')) ?: 'Employé',
        );
    }

    private function seedUser(
        string $id,
        UserRole $role,
        string $code,
        string $name,
    ): ?User {
        $user = User::query()->find($id);

        if ($user !== null) {
            return null;
        }

        $credentials = CodeHasher::credentials($code);

        $user = User::query()->create([
            'id' => $id,
            'name' => $name,
            'role' => $role,
            'code_hash' => $credentials['code_hash'],
            'offline_salt' => $credentials['offline_salt'],
            'offline_hash' => $credentials['offline_hash'],
            'code_version' => 1,
            'must_change_code' => $this->mustChange($code),
            'is_active' => true,
        ]);

        $revision = app(RevisionService::class)->next(
            'user_codes',
            $user->id,
            null,
            RevisionChangeKind::Upsert,
        );

        $user->forceFill(['server_revision' => $revision])->save();

        return $user;
    }

    private function mustChange(string $code): bool
    {
        return strlen($code) < (int) config('poteau.code_min_length')
            || in_array($code, ['1234', '5678'], true);
    }
}
