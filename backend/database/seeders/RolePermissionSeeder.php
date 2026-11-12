<?php

namespace Database\Seeders;

use Illuminate\Database\Seeder;
use Spatie\Permission\Models\Permission;
use Spatie\Permission\Models\Role;
use Spatie\Permission\PermissionRegistrar;

class RolePermissionSeeder extends Seeder
{
    public function run(): void
    {
        app(PermissionRegistrar::class)->forgetCachedPermissions();

        $permissions = [
            'documents.manage',
            'documents.delete',
            'documents.audit',
            'materials.manage',
            'clients.manage',
            'notes.manage',
            'settings.manage',
            'reports.view',
            'devices.manage',
            'conflicts.manage',
            'sync.push',
        ];

        $permissionModels = [];

        foreach ($permissions as $permission) {
            $permissionModels[$permission] = Permission::findOrCreate($permission, 'web');
        }

        app(PermissionRegistrar::class)->forgetCachedPermissions();

        $owner = Role::findOrCreate('owner', 'web');
        $employee = Role::findOrCreate('employee', 'web');

        $owner->syncPermissions(array_values($permissionModels));
        $employee->syncPermissions([
            $permissionModels['documents.manage'],
            $permissionModels['clients.manage'],
            $permissionModels['notes.manage'],
            $permissionModels['sync.push'],
        ]);
    }
}
