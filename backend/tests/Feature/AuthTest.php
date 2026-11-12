<?php

namespace Tests\Feature;

use App\Models\Device;
use App\Models\User;
use App\Support\CodeHasher;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Str;
use Tests\TestCase;

class AuthTest extends TestCase
{
    use RefreshDatabase;

    public function test_owner_can_login_with_code_and_receive_a_device_token(): void
    {
        $owner = User::factory()->owner()->withCode('123456')->create();
        $deviceId = (string) Str::uuid();

        $response = $this->postJson('/api/v1/auth/login', [
            'code' => '123456',
            'device' => [
                'id' => $deviceId,
                'name' => 'Téléphone test',
                'platform' => 'android',
                'app_version' => '1.0.0',
            ],
        ]);

        $response->assertOk()
            ->assertJsonPath('user.id', $owner->id)
            ->assertJsonPath('user.role', 'owner')
            ->assertJsonStructure([
                'token',
                'user' => ['id', 'name', 'role'],
                'settings' => ['name'],
                'offline_codes',
                'code_policy',
                'bootstrap_required',
                'server_revision',
            ]);

        $this->assertDatabaseHas('devices', [
            'id' => $deviceId,
            'last_user_id' => $owner->id,
        ]);

        $this->assertDatabaseHas('personal_access_tokens', [
            'device_id' => $deviceId,
        ]);
    }

    public function test_employee_can_login(): void
    {
        User::factory()->employee()->withCode('654321')->create();

        $this->postJson('/api/v1/auth/login', [
            'code' => '654321',
            'device' => ['id' => (string) Str::uuid()],
        ])->assertOk()->assertJsonPath('user.role', 'employee');
    }

    public function test_wrong_code_is_rejected(): void
    {
        User::factory()->owner()->withCode('123456')->create();

        $this->postJson('/api/v1/auth/login', [
            'code' => '000000',
            'device' => ['id' => (string) Str::uuid()],
        ])->assertStatus(422)->assertJsonValidationErrors('code');
    }

    public function test_device_header_must_match_the_token(): void
    {
        User::factory()->owner()->withCode('123456')->create();
        $deviceId = (string) Str::uuid();

        $token = $this->postJson('/api/v1/auth/login', [
            'code' => '123456',
            'device' => ['id' => $deviceId],
        ])->json('token');

        $this->getJson('/api/v1/auth/me', [
            'Authorization' => 'Bearer '.$token,
        ])->assertStatus(401);

        $this->getJson('/api/v1/auth/me', [
            'Authorization' => 'Bearer '.$token,
            'X-Device-Id' => (string) Str::uuid(),
        ])->assertStatus(401);

        $this->getJson('/api/v1/auth/me', [
            'Authorization' => 'Bearer '.$token,
            'X-Device-Id' => $deviceId,
        ])->assertOk()->assertJsonPath('user.role', 'owner');
    }

    public function test_logout_revokes_the_current_token(): void
    {
        User::factory()->owner()->withCode('123456')->create();
        $deviceId = (string) Str::uuid();

        $token = $this->postJson('/api/v1/auth/login', [
            'code' => '123456',
            'device' => ['id' => $deviceId],
        ])->json('token');

        $headers = [
            'Authorization' => 'Bearer '.$token,
            'X-Device-Id' => $deviceId,
        ];

        $this->postJson('/api/v1/auth/logout', [], $headers)->assertNoContent();
        $this->app['auth']->forgetGuards();
        $this->getJson('/api/v1/auth/me', $headers)->assertStatus(401);
    }

    public function test_owner_can_change_an_employee_code_online(): void
    {
        User::factory()->owner()->withCode('123456')->create();
        $employee = User::factory()->employee()->withCode('654321')->create();
        $deviceId = (string) Str::uuid();

        $token = $this->postJson('/api/v1/auth/login', [
            'code' => '123456',
            'device' => ['id' => $deviceId],
        ])->json('token');

        $headers = [
            'Authorization' => 'Bearer '.$token,
            'X-Device-Id' => $deviceId,
        ];

        $this->putJson('/api/v1/auth/codes', [
            'current_code' => '123456',
            'target_role' => 'employee',
            'new_code' => '112233',
        ], $headers)->assertOk();

        $employee->refresh();
        $this->assertTrue(CodeHasher::verifyOffline('112233', $employee->offline_salt, $employee->offline_hash));

        $this->postJson('/api/v1/auth/login', [
            'code' => '112233',
            'device' => ['id' => (string) Str::uuid()],
        ])->assertOk()->assertJsonPath('user.role', 'employee');

        $this->postJson('/api/v1/auth/login', [
            'code' => '654321',
            'device' => ['id' => (string) Str::uuid()],
        ])->assertStatus(422);
    }

    public function test_employee_cannot_change_codes(): void
    {
        User::factory()->employee()->withCode('654321')->create();
        $deviceId = (string) Str::uuid();

        $token = $this->postJson('/api/v1/auth/login', [
            'code' => '654321',
            'device' => ['id' => $deviceId],
        ])->json('token');

        $this->putJson('/api/v1/auth/codes', [
            'current_code' => '654321',
            'target_role' => 'owner',
            'new_code' => '112233',
        ], [
            'Authorization' => 'Bearer '.$token,
            'X-Device-Id' => $deviceId,
        ])->assertStatus(403);
    }

    public function test_code_change_requires_the_current_code(): void
    {
        User::factory()->owner()->withCode('123456')->create();
        $deviceId = (string) Str::uuid();

        $token = $this->postJson('/api/v1/auth/login', [
            'code' => '123456',
            'device' => ['id' => $deviceId],
        ])->json('token');

        $this->putJson('/api/v1/auth/codes', [
            'current_code' => '999999',
            'target_role' => 'owner',
            'new_code' => '112233',
        ], [
            'Authorization' => 'Bearer '.$token,
            'X-Device-Id' => $deviceId,
        ])->assertStatus(422)->assertJsonValidationErrors('current_code');
    }

    public function test_owner_can_reset_both_codes_to_defaults(): void
    {
        User::factory()->owner()->withCode('123456')->create();
        $employee = User::factory()->employee()->withCode('654321')->create();
        $deviceId = (string) Str::uuid();

        $token = $this->postJson('/api/v1/auth/login', [
            'code' => '123456',
            'device' => ['id' => $deviceId],
        ])->json('token');

        $this->postJson('/api/v1/auth/codes/reset', [
            'current_code' => '123456',
            'target_role' => 'all',
        ], [
            'Authorization' => 'Bearer '.$token,
            'X-Device-Id' => $deviceId,
        ])->assertOk();

        $employee->refresh();
        $this->assertTrue(CodeHasher::verifyOffline(
            (string) config('poteau.default_employee_code'),
            $employee->offline_salt,
            $employee->offline_hash,
        ));

        $this->postJson('/api/v1/auth/login', [
            'code' => (string) config('poteau.default_employee_code'),
            'device' => ['id' => (string) Str::uuid()],
        ])->assertOk()->assertJsonPath('user.role', 'employee');
    }

    public function test_owner_can_revoke_a_device(): void
    {
        User::factory()->owner()->withCode('123456')->create();
        $ownerDevice = (string) Str::uuid();
        $otherDevice = (string) Str::uuid();

        $ownerToken = $this->postJson('/api/v1/auth/login', [
            'code' => '123456',
            'device' => ['id' => $ownerDevice],
        ])->json('token');

        $otherToken = $this->postJson('/api/v1/auth/login', [
            'code' => '123456',
            'device' => ['id' => $otherDevice],
        ])->json('token');

        $headers = [
            'Authorization' => 'Bearer '.$ownerToken,
            'X-Device-Id' => $ownerDevice,
        ];

        $this->deleteJson('/api/v1/auth/devices/'.$otherDevice, [], $headers)
            ->assertNoContent();

        $this->app['auth']->forgetGuards();

        $this->getJson('/api/v1/auth/me', [
            'X-Device-Id' => $otherDevice,
            'Authorization' => 'Bearer '.$otherToken,
        ])->assertStatus(401);

        $this->assertDatabaseMissing('personal_access_tokens', [
            'device_id' => $otherDevice,
        ]);

        $this->assertNotNull(Device::query()->find($otherDevice)?->revoked_at);
    }

    public function test_health_endpoint_reports_ok(): void
    {
        $this->getJson('/api/v1/health')
            ->assertOk()
            ->assertJsonPath('status', 'ok')
            ->assertJsonPath('database', 'ok');
    }
}
