<?php

namespace Tests\Feature;

use App\Models\Material;
use App\Models\User;
use Database\Seeders\RolePermissionSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Str;
use Tests\TestCase;

class SyncCoreTest extends TestCase
{
    use RefreshDatabase;

    private User $owner;

    private string $deviceId;

    private string $token;

    /** @var array<string, string> */
    private array $headers;

    protected function setUp(): void
    {
        parent::setUp();

        $this->seed(RolePermissionSeeder::class);
        $this->owner = User::factory()->owner()->withCode('123456')->create();
        $this->loginAs($this->owner, '123456');
    }

    public function test_material_push_is_idempotent_and_resolves_with_lww(): void
    {
        $materialId = (string) Str::uuid();
        $op = $this->materialOperation($materialId, 'Chandelle 3,20 m', 100);

        $first = $this->push([$op]);
        $first->assertOk()->assertJsonPath('results.0.status', 'applied');
        $this->assertDatabaseHas('materials', [
            'id' => $materialId,
            'total_quantity' => 100,
        ]);

        $duplicate = $this->push([$op]);
        $duplicate->assertOk()->assertJsonPath('results.0.status', 'duplicate');
        $this->assertDatabaseCount('materials', 1);

        $newer = $this->materialOperation(
            $materialId,
            'Chandelle 3,20 m',
            120,
            now()->addMinute()->toIso8601String(),
        );
        $newerResponse = $this->push([$newer]);
        $newerResponse->assertOk()->assertJsonPath('results.0.status', 'applied');
        $this->assertDatabaseHas('materials', ['id' => $materialId, 'total_quantity' => 120]);

        $older = $this->materialOperation(
            $materialId,
            'Chandelle 3,20 m',
            90,
            now()->subMinute()->toIso8601String(),
        );
        $this->push([$older])->assertOk()->assertJsonPath('results.0.status', 'conflict');
        $this->assertDatabaseHas('materials', ['id' => $materialId, 'total_quantity' => 120]);

        $pull = $this->getJson('/api/v1/sync/pull?cursor=0&limit=200', $this->headers);
        $pull->assertOk();
        $changes = collect($pull->json('changes'));
        $materialChange = $changes->firstWhere('entity', 'material');

        $this->assertNotNull($materialChange);
        $this->assertSame(120, $materialChange['data']['total_quantity']);
    }

    public function test_employee_cannot_push_materials_but_can_push_clients(): void
    {
        $employee = User::factory()->employee()->withCode('654321')->create();
        $employeeAuth = $this->loginAs($employee, '654321');

        $materialId = (string) Str::uuid();
        $this->push(
            [$this->materialOperation($materialId, 'Planche 30 cm', 10)],
            headers: $employeeAuth['headers'],
        )->assertOk()->assertJsonPath('results.0.status', 'rejected')
            ->assertJsonPath('results.0.error_code', 'OWNER_ONLY');

        $clientId = (string) Str::uuid();
        $this->push([[
            'op_id' => (string) Str::uuid(),
            'action' => 'upsert',
            'entity' => 'client',
            'entity_id' => $clientId,
            'client_updated_at' => now()->toIso8601String(),
            'payload' => [
                'id' => $clientId,
                'type' => 'individual',
                'name' => 'Client créé par employé',
                'phone' => '+229 97000000',
            ],
        ]], headers: $employeeAuth['headers'])
            ->assertOk()
            ->assertJsonPath('results.0.status', 'applied');

        $this->assertDatabaseHas('clients', ['id' => $clientId]);
    }

    public function test_pull_paginates_with_a_stable_cursor(): void
    {
        foreach (['A', 'B', 'C'] as $name) {
            $this->push([
                $this->materialOperation((string) Str::uuid(), 'Matériel '.$name, 10),
            ])->assertOk();
        }

        $first = $this->getJson('/api/v1/sync/pull?cursor=0&limit=2', $this->headers)
            ->assertOk()
            ->assertJsonPath('has_more', true);

        $this->assertCount(2, $first->json('changes'));
        $cursor = (int) $first->json('cursor');
        $this->assertGreaterThan(0, $cursor);

        $second = $this->getJson('/api/v1/sync/pull?cursor='.$cursor.'&limit=2', $this->headers)
            ->assertOk()
            ->assertJsonPath('has_more', false);

        $this->assertCount(1, $second->json('changes'));
    }

    public function test_settings_push_uses_lww(): void
    {
        $payload = [
            'name' => 'ETS POTEAU TECK',
            'activities' => 'Location',
            'address' => 'Savè',
            'phone1' => '+229 97 00 00 00',
            'phone2' => null,
            'email' => 'contact@example.com',
            'rccm' => 'RCCM',
            'ifu' => 'IFU',
            'footer_text' => 'Merci',
            'contract_text' => 'Contrat',
            'logo_base64' => null,
            'logo_file_name' => null,
            'accent_color_value' => 0xFF1F7A4D,
            'owner_name' => 'Armel',
            'employee_name' => 'Employé',
        ];

        $op = [
            'op_id' => (string) Str::uuid(),
            'action' => 'upsert',
            'entity' => 'settings',
            'entity_id' => '1',
            'client_updated_at' => now()->toIso8601String(),
            'payload' => $payload,
        ];

        $this->push([$op])->assertOk()->assertJsonPath('results.0.status', 'applied');
        $this->assertDatabaseHas('company_settings', [
            'id' => 1,
            'email' => 'contact@example.com',
        ]);

        $stale = $op;
        $stale['op_id'] = (string) Str::uuid();
        $stale['client_updated_at'] = now()->subMinute()->toIso8601String();
        $stale['payload']['email'] = 'stale@example.com';

        $this->push([$stale])->assertOk()->assertJsonPath('results.0.status', 'conflict');
        $this->assertDatabaseHas('company_settings', [
            'id' => 1,
            'email' => 'contact@example.com',
        ]);

        $this->app['auth']->forgetGuards();
        $login = $this->postJson('/api/v1/auth/login', [
            'code' => '123456',
            'device' => ['id' => (string) Str::uuid()],
        ])->assertOk();

        $this->assertFalse($login->json('bootstrap_required'));
    }

    public function test_number_ranges_are_idempotent_and_do_not_overlap(): void
    {
        $requestId = (string) Str::uuid();

        $first = $this->postJson('/api/v1/number-ranges/allocate', [
            'document_type' => 'invoice',
            'request_id' => $requestId,
        ], $this->headers)->assertOk();

        $firstStart = $first->json('number_range.start');
        $firstEnd = $first->json('number_range.end');
        $this->assertSame(1, $firstStart);
        $this->assertSame(200, $firstEnd);

        $again = $this->postJson('/api/v1/number-ranges/allocate', [
            'document_type' => 'invoice',
            'request_id' => $requestId,
        ], $this->headers)->assertOk();

        $this->assertSame($firstStart, $again->json('number_range.start'));
        $this->assertSame($firstEnd, $again->json('number_range.end'));

        $second = $this->postJson('/api/v1/number-ranges/allocate', [
            'document_type' => 'invoice',
        ], $this->headers)->assertOk();

        $this->assertSame(201, $second->json('number_range.start'));
        $this->assertSame(400, $second->json('number_range.end'));

        $quote = $this->postJson('/api/v1/number-ranges/allocate', [
            'document_type' => 'quote',
        ], $this->headers)->assertOk();

        $this->assertSame(1, $quote->json('number_range.start'));
    }

    public function test_note_audit_and_stock_movements_are_append_only_and_audit_is_owner_only(): void
    {
        $materialId = (string) Str::uuid();
        $this->push([$this->materialOperation($materialId, 'Planche 30 cm', 20)])
            ->assertOk();

        $noteId = (string) Str::uuid();
        $this->push([[
            'op_id' => (string) Str::uuid(),
            'action' => 'upsert',
            'entity' => 'note',
            'entity_id' => $noteId,
            'client_updated_at' => now()->toIso8601String(),
            'payload' => [
                'id' => $noteId,
                'text' => 'Note test',
                'author' => 'Armel',
                'author_role' => 'owner',
                'created_at' => now()->toIso8601String(),
            ],
        ]])->assertOk()->assertJsonPath('results.0.status', 'applied');

        $auditId = (string) Str::uuid();
        $auditOp = [
            'op_id' => (string) Str::uuid(),
            'action' => 'upsert',
            'entity' => 'audit_entry',
            'entity_id' => $auditId,
            'client_updated_at' => now()->toIso8601String(),
            'payload' => [
                'id' => $auditId,
                'document_id' => null,
                'at' => now()->toIso8601String(),
                'user_name' => 'Armel',
                'field' => 'Création',
                'old_value' => null,
                'new_value' => 'Document créé',
            ],
        ];

        $this->push([$auditOp])->assertOk()->assertJsonPath('results.0.status', 'applied');
        $this->assertDatabaseCount('audit_entries', 1);

        $movementId = (string) Str::uuid();
        $this->push([[
            'op_id' => (string) Str::uuid(),
            'action' => 'upsert',
            'entity' => 'stock_movement',
            'entity_id' => $movementId,
            'client_updated_at' => now()->toIso8601String(),
            'payload' => [
                'id' => $movementId,
                'material_id' => $materialId,
                'type' => 'out',
                'quantity' => 5,
                'document_id' => null,
                'document_number' => null,
                'date' => now()->toIso8601String(),
                'user_name' => 'Armel',
            ],
        ]])->assertOk()->assertJsonPath('results.0.status', 'applied');

        $employee = User::factory()->employee()->withCode('654321')->create();
        $employeeAuth = $this->loginAs($employee, '654321');

        $employeePull = $this->getJson('/api/v1/sync/pull?cursor=0&limit=200', $employeeAuth['headers']);
        $employeePull->assertOk();
        $employeeEntities = collect($employeePull->json('changes'))->pluck('entity');
        $this->assertFalse($employeeEntities->contains('audit_entry'));
        $this->assertTrue($employeeEntities->contains('material'));

        $this->app['auth']->forgetGuards();
        $ownerPull = $this->getJson('/api/v1/sync/pull?cursor=0&limit=200', $this->headers);
        $ownerPull->assertOk();
        $ownerEntities = collect($ownerPull->json('changes'))->pluck('entity');
        $this->assertTrue($ownerEntities->contains('audit_entry'));
        $this->assertTrue($ownerEntities->contains('stock_movement'));
        $this->assertTrue($ownerEntities->contains('note'));
    }

    /**
     * @param  array<int, array<string, mixed>>  $operations
     * @param  array<string, string>|null  $headers
     */
    private function push(array $operations, ?array $headers = null): \Illuminate\Testing\TestResponse
    {
        $headers ??= $this->headers;

        return $this->postJson('/api/v1/sync/push', [
            'schema_version' => 1,
            'device_id' => $headers['X-Device-Id'],
            'operations' => $operations,
        ], $headers);
    }

    /**
     * @return array<string, mixed>
     */
    private function materialOperation(
        string $materialId,
        string $name,
        int $quantity,
        ?string $updatedAt = null,
    ): array {
        return [
            'op_id' => (string) Str::uuid(),
            'action' => 'upsert',
            'entity' => 'material',
            'entity_id' => $materialId,
            'client_updated_at' => $updatedAt ?? now()->toIso8601String(),
            'payload' => [
                'id' => $materialId,
                'name' => $name,
                'detail' => null,
                'total_quantity' => $quantity,
                'is_active' => true,
                'created_at' => now()->toIso8601String(),
            ],
        ];
    }

    /**
     * @return array{deviceId: string, token: string, headers: array<string, string>}
     */
    private function loginAs(User $user, string $code): array
    {
        $deviceId = (string) Str::uuid();

        $response = $this->postJson('/api/v1/auth/login', [
            'code' => $code,
            'device' => ['id' => $deviceId, 'name' => 'Test'],
        ]);

        $response->assertOk();
        $this->app['auth']->forgetGuards();
        $token = (string) $response->json('token');

        $auth = [
            'deviceId' => $deviceId,
            'token' => $token,
            'headers' => [
                'Authorization' => 'Bearer '.$token,
                'X-Device-Id' => $deviceId,
            ],
        ];

        if ($user->is($this->owner)) {
            $this->deviceId = $deviceId;
            $this->token = $token;
            $this->headers = $auth['headers'];
        }

        return $auth;
    }
}
