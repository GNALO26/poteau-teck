<?php

namespace Tests\Feature;

use App\Models\User;
use App\Services\Sync\RevisionService;
use App\Support\CodeHasher;
use Illuminate\Support\Str;
use Tests\Concerns\RefreshesMongoDatabase;
use Tests\TestCase;

class UserManagementTest extends TestCase
{
    use RefreshesMongoDatabase;

    private User $owner;

    /** @var array<string, string> */
    private array $headers;

    protected function setUp(): void
    {
        parent::setUp();

        $this->owner = User::factory()->owner()->withCode('123456')->create();
        $this->loginAs($this->owner, '123456');
    }

    public function test_owner_can_create_named_employees_with_personal_codes(): void
    {
        $first = $this->postJson('/api/v1/users', [
            'name' => 'Awa Dossou',
            'code' => '246810',
        ], $this->headers);

        $first->assertCreated()
            ->assertJsonPath('user.name', 'Awa Dossou')
            ->assertJsonPath('user.role', 'employee')
            ->assertJsonPath('user.is_active', true);

        $second = $this->postJson('/api/v1/users', [
            'name' => 'Koffi Adjovi',
            'code' => '135790',
        ], $this->headers);

        $second->assertCreated()
            ->assertJsonPath('user.name', 'Koffi Adjovi');

        $this->assertDatabaseCount('users', 3);

        $firstUserId = (string) $first->json('user.id');
        $offline = collect($first->json('offline_codes'))->keyBy('id');
        $this->assertSame('Awa Dossou', $offline[$firstUserId]['name']);
        $this->assertTrue($offline[$firstUserId]['is_active']);

        $this->app['auth']->forgetGuards();

        $this->postJson('/api/v1/auth/login', [
            'code' => '246810',
            'device' => ['id' => (string) Str::uuid()],
        ])->assertOk()->assertJsonPath('user.name', 'Awa Dossou');

        $this->postJson('/api/v1/auth/login', [
            'code' => '135790',
            'device' => ['id' => (string) Str::uuid()],
        ])->assertOk()->assertJsonPath('user.name', 'Koffi Adjovi');

        $this->postJson('/api/v1/auth/login', [
            'code' => '123456',
            'device' => ['id' => (string) Str::uuid()],
        ])->assertOk()->assertJsonPath('user.role', 'owner');
    }

    public function test_codes_must_be_unique_and_formatted(): void
    {
        $this->postJson('/api/v1/users', [
            'name' => 'Awa Dossou',
            'code' => '246810',
        ], $this->headers)->assertCreated();

        $this->postJson('/api/v1/users', [
            'name' => 'Koffi Adjovi',
            'code' => '246810',
        ], $this->headers)->assertStatus(422)->assertJsonValidationErrors('code');

        $this->postJson('/api/v1/users', [
            'name' => 'Koffi Adjovi',
            'code' => '123456',
        ], $this->headers)->assertStatus(422)->assertJsonValidationErrors('code');

        $this->postJson('/api/v1/users', [
            'name' => 'Koffi Adjovi',
            'code' => '12ab',
        ], $this->headers)->assertStatus(422)->assertJsonValidationErrors('code');
    }

    public function test_owner_can_rename_and_deactivate_an_employee(): void
    {
        $created = $this->postJson('/api/v1/users', [
            'name' => 'Awa Dossou',
            'code' => '246810',
        ], $this->headers)->assertCreated();

        $employeeId = (string) $created->json('user.id');
        $employeeDevice = (string) Str::uuid();
        $this->app['auth']->forgetGuards();

        $employeeToken = $this->postJson('/api/v1/auth/login', [
            'code' => '246810',
            'device' => ['id' => $employeeDevice],
        ])->assertOk()->json('token');

        $employeeHeaders = [
            'Authorization' => 'Bearer '.$employeeToken,
            'X-Device-Id' => $employeeDevice,
        ];

        $this->getJson('/api/v1/auth/me', $employeeHeaders)
            ->assertOk()
            ->assertJsonPath('user.name', 'Awa Dossou');

        $this->app['auth']->forgetGuards();

        $this->patchJson('/api/v1/users/'.$employeeId, [
            'name' => 'Awa Dossou-Hounkpatin',
        ], $this->headers)
            ->assertOk()
            ->assertJsonPath('user.name', 'Awa Dossou-Hounkpatin');

        $this->app['auth']->forgetGuards();

        $this->getJson('/api/v1/auth/me', $employeeHeaders)
            ->assertOk()
            ->assertJsonPath('user.name', 'Awa Dossou-Hounkpatin');

        $this->app['auth']->forgetGuards();

        $this->patchJson('/api/v1/users/'.$employeeId, [
            'is_active' => false,
        ], $this->headers)
            ->assertOk()
            ->assertJsonPath('user.is_active', false);

        $this->assertDatabaseCount('personal_access_tokens', 1);
        $this->app['auth']->forgetGuards();

        $this->getJson('/api/v1/auth/me', $employeeHeaders)->assertStatus(401);

        $this->postJson('/api/v1/auth/login', [
            'code' => '246810',
            'device' => ['id' => (string) Str::uuid()],
        ])->assertStatus(422);

        $this->app['auth']->forgetGuards();

        $this->patchJson('/api/v1/users/'.$employeeId, [
            'is_active' => true,
        ], $this->headers)
            ->assertOk()
            ->assertJsonPath('user.is_active', true);

        $this->postJson('/api/v1/auth/login', [
            'code' => '246810',
            'device' => ['id' => (string) Str::uuid()],
        ])->assertOk()->assertJsonPath('user.name', 'Awa Dossou-Hounkpatin');
    }

    public function test_owner_can_set_an_employee_code_without_affecting_others(): void
    {
        $awa = $this->postJson('/api/v1/users', [
            'name' => 'Awa Dossou',
            'code' => '246810',
        ], $this->headers)->assertCreated();

        $koffi = $this->postJson('/api/v1/users', [
            'name' => 'Koffi Adjovi',
            'code' => '135790',
        ], $this->headers)->assertCreated();

        $awaId = (string) $awa->json('user.id');
        $koffiId = (string) $koffi->json('user.id');

        $this->putJson('/api/v1/users/'.$awaId.'/code', [
            'current_code' => '999999',
            'new_code' => '112233',
        ], $this->headers)->assertStatus(422)->assertJsonValidationErrors('current_code');

        $this->putJson('/api/v1/users/'.$awaId.'/code', [
            'current_code' => '123456',
            'new_code' => '135790',
        ], $this->headers)->assertStatus(422)->assertJsonValidationErrors('new_code');

        $this->putJson('/api/v1/users/'.$awaId.'/code', [
            'current_code' => '123456',
            'new_code' => '112233',
        ], $this->headers)
            ->assertOk()
            ->assertJsonPath('user.id', $awaId);

        $this->assertDatabaseHas('users', [
            'id' => $awaId,
            'code_version' => 2,
        ]);

        $stored = User::query()->findOrFail($awaId);
        $this->assertTrue(CodeHasher::verifyOffline('112233', $stored->offline_salt, $stored->offline_hash));
        $this->assertSame($koffiId, (string) $koffi->json('user.id'));

        $this->app['auth']->forgetGuards();

        $this->postJson('/api/v1/auth/login', [
            'code' => '112233',
            'device' => ['id' => (string) Str::uuid()],
        ])->assertOk()->assertJsonPath('user.id', $awaId);

        $this->postJson('/api/v1/auth/login', [
            'code' => '135790',
            'device' => ['id' => (string) Str::uuid()],
        ])->assertOk()->assertJsonPath('user.id', $koffiId);

        $this->postJson('/api/v1/auth/login', [
            'code' => '246810',
            'device' => ['id' => (string) Str::uuid()],
        ])->assertStatus(422);
    }

    public function test_employee_accounts_cannot_manage_users_or_owner(): void
    {
        $created = $this->postJson('/api/v1/users', [
            'name' => 'Awa Dossou',
            'code' => '246810',
        ], $this->headers)->assertCreated();

        $employeeId = (string) $created->json('user.id');
        $this->app['auth']->forgetGuards();

        $deviceId = (string) Str::uuid();
        $token = $this->postJson('/api/v1/auth/login', [
            'code' => '246810',
            'device' => ['id' => $deviceId],
        ])->json('token');

        $employeeHeaders = [
            'Authorization' => 'Bearer '.$token,
            'X-Device-Id' => $deviceId,
        ];

        $this->getJson('/api/v1/users', $employeeHeaders)->assertStatus(403);
        $this->postJson('/api/v1/users', [
            'name' => 'Interdit',
            'code' => '555555',
        ], $employeeHeaders)->assertStatus(403);
        $this->patchJson('/api/v1/users/'.$employeeId, [
            'name' => 'Interdit',
        ], $employeeHeaders)->assertStatus(403);
        $this->putJson('/api/v1/users/'.$employeeId.'/code', [
            'current_code' => '246810',
            'new_code' => '555555',
        ], $employeeHeaders)->assertStatus(403);

        $this->app['auth']->forgetGuards();

        $this->patchJson('/api/v1/users/'.$this->owner->id, [
            'name' => 'Propriétaire modifié',
        ], $this->headers)->assertStatus(422);

        $this->patchJson('/api/v1/users/'.$this->owner->id, [
            'is_active' => false,
        ], $this->headers)->assertStatus(422);

        $this->getJson('/api/v1/users', $this->headers)
            ->assertOk()
            ->assertJsonCount(2, 'users');
    }

    public function test_deactivated_employee_is_removed_from_offline_codes_and_synced_via_pull(): void
    {
        $created = $this->postJson('/api/v1/users', [
            'name' => 'Awa Dossou',
            'code' => '246810',
        ], $this->headers)->assertCreated();

        $employeeId = (string) $created->json('user.id');

        $this->patchJson('/api/v1/users/'.$employeeId, [
            'is_active' => false,
        ], $this->headers)
            ->assertOk()
            ->assertJsonPath('user.is_active', false);

        $codes = collect($this->getJson('/api/v1/auth/credentials', $this->headers)
            ->assertOk()
            ->json('offline_codes'));
        $this->assertFalse($codes->contains('id', $employeeId));

        $revisions = app(RevisionService::class)->current();
        $this->assertGreaterThan(0, $revisions);

        $pull = $this->getJson('/api/v1/sync/pull?cursor=0&limit=200', $this->headers)
            ->assertOk();

        $changes = collect($pull->json('changes'))
            ->where('entity', 'user_codes')
            ->where('id', $employeeId)
            ->values();

        $this->assertNotEmpty($changes);
        $this->assertFalse((bool) $changes->last()['data']['is_active']);
        $this->assertSame('Awa Dossou', $changes->last()['data']['name']);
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

        $auth = [
            'deviceId' => $deviceId,
            'token' => (string) $response->json('token'),
            'headers' => [
                'Authorization' => 'Bearer '.$response->json('token'),
                'X-Device-Id' => $deviceId,
            ],
        ];

        $this->headers = $auth['headers'];

        return $auth;
    }
}
