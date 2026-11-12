<?php

namespace Database\Seeders;

use App\Enums\RevisionChangeKind;
use App\Enums\UserRole;
use App\Models\User;
use App\Services\Sync\RevisionService;
use App\Support\CodeHasher;
use Illuminate\Database\Seeder;
use Spatie\Permission\Models\Role;

class UserSeeder extends Seeder
{
    private const OWNER_ID = '00000000-0000-0000-0000-000000000101';

    private const EMPLOYEE_ID = '00000000-0000-0000-0000-000000000102';

    public function run(): void
    {
        $this->seedUser(
            self::OWNER_ID,
            'owner',
            UserRole::Owner,
            (string) env('INITIAL_OWNER_CODE', '1234'),
            (string) env('INITIAL_OWNER_NAME', 'Armel'),
        );

        $this->seedUser(
            self::EMPLOYEE_ID,
            'employee',
            UserRole::Employee,
            (string) env('INITIAL_EMPLOYEE_CODE', '5678'),
            (string) env('INITIAL_EMPLOYEE_NAME', 'Employé'),
        );
    }

    private function seedUser(
        string $id,
        string $roleName,
        UserRole $role,
        string $code,
        string $name,
    ): void {
        $user = User::query()->find($id);

        if ($user === null) {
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
        }

        $user->syncRoles([Role::findOrCreate($roleName, 'web')]);
    }

    private function mustChange(string $code): bool
    {
        return strlen($code) < (int) config('poteau.code_min_length')
            || in_array($code, ['1234', '5678'], true);
    }
}
