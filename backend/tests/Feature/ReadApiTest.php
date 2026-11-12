<?php

namespace Tests\Feature;

use App\Models\User;
use Database\Seeders\RolePermissionSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Illuminate\Testing\TestResponse;
use Tests\TestCase;

class ReadApiTest extends TestCase
{
    use RefreshDatabase;

    private User $owner;

    /** @var array<string, string> */
    private array $headers;

    protected function setUp(): void
    {
        parent::setUp();

        $this->seed(RolePermissionSeeder::class);
        $this->owner = User::factory()->owner()->withCode('123456')->create();
        $this->loginAs($this->owner, '123456');
    }

    public function test_owner_can_read_the_business_data(): void
    {
        $material = $this->createMaterial('Chandelle 3,20 m', 100);
        $documentId = $this->createInvoice($material, quantity: 2, unitPrice: 5000);

        $this->getJson('/api/v1/materials', $this->headers)
            ->assertOk()
            ->assertJsonPath('data.0.id', $material);

        $this->getJson('/api/v1/documents', $this->headers)
            ->assertOk()
            ->assertJsonPath('data.0.id', $documentId)
            ->assertJsonPath('data.0.total', 10000);

        $this->getJson('/api/v1/documents/'.$documentId, $this->headers)
            ->assertOk()
            ->assertJsonPath('document.id', $documentId)
            ->assertJsonPath('document.lines.0.amount', 10000);

        $this->getJson('/api/v1/stock', $this->headers)
            ->assertOk()
            ->assertJsonPath('levels.0.material_id', $material)
            ->assertJsonPath('levels.0.available', 98);

        $this->getJson('/api/v1/settings', $this->headers)
            ->assertOk()
            ->assertJsonStructure(['settings' => ['name', 'logo_base64']]);
    }

    public function test_bilans_follow_departure_and_payment_dates(): void
    {
        $material = $this->createMaterial('Chandelle', 10);
        $documentId = $this->createInvoice($material, quantity: 1, unitPrice: 10000);

        $document = $this->getJson('/api/v1/documents/'.$documentId, $this->headers)->json('document');

        $paymentId = (string) Str::uuid();
        $document['payments'] = [[
            'id' => $paymentId,
            'amount' => 4000,
            'date' => now()->format('Y-m-d'),
            'user_name' => 'Armel',
        ]];

        $this->pushDocument($document, updatedAt: now()->addMinute()->toIso8601String())
            ->assertOk();

        $today = now()->format('Y-m-d');

        $this->getJson('/api/v1/bilans?from='.$today.'&to='.$today, $this->headers)
            ->assertOk()
            ->assertJsonPath('billed', 10000)
            ->assertJsonPath('received', 4000)
            ->assertJsonPath('outstanding', 6000)
            ->assertJsonPath('by_material.0.amount', 10000);
    }

    public function test_employee_cannot_read_owner_reports_or_audit(): void
    {
        $material = $this->createMaterial('Chandelle', 10);
        $documentId = $this->createInvoice($material, quantity: 1, unitPrice: 1000);

        $employee = User::factory()->employee()->withCode('654321')->create();
        $employeeAuth = $this->loginAs($employee, '654321');

        $this->getJson('/api/v1/documents/'.$documentId.'/audit', $employeeAuth['headers'])
            ->assertStatus(403);

        $this->getJson('/api/v1/bilans?from=2026-01-01&to=2026-12-31', $employeeAuth['headers'])
            ->assertStatus(403);

        $this->getJson('/api/v1/conflicts', $employeeAuth['headers'])
            ->assertStatus(403);

        $this->getJson('/api/v1/materials', $employeeAuth['headers'])
            ->assertOk();
    }

    public function test_verify_stock_clears_the_flag_and_resolves_conflicts(): void
    {
        $material = $this->createMaterial('Planche rare', 1);
        $documentId = $this->createInvoice($material, quantity: 2, unitPrice: 5000);

        $this->getJson('/api/v1/documents/'.$documentId, $this->headers)
            ->assertOk()
            ->assertJsonPath('document.stock_to_verify', true);

        $conflicts = $this->getJson('/api/v1/conflicts', $this->headers)
            ->assertOk()
            ->json('data');

        $this->assertSame('stock', $conflicts[0]['type']);

        $this->postJson('/api/v1/documents/'.$documentId.'/verify-stock', [], $this->headers)
            ->assertOk()
            ->assertJsonPath('document.stock_to_verify', false);

        $this->assertDatabaseHas('documents', [
            'id' => $documentId,
            'stock_to_verify' => false,
        ]);

        $this->assertDatabaseMissing('sync_conflicts', [
            'document_id' => $documentId,
            'type' => 'stock',
            'resolved_at' => null,
        ]);
    }

    public function test_pdf_can_be_archived_and_downloaded(): void
    {
        Storage::fake('local');
        config(['poteau.pdf_disk' => 'local']);

        $material = $this->createMaterial('Planche', 10);
        $documentId = $this->createInvoice($material, quantity: 1, unitPrice: 1000);

        $file = UploadedFile::fake()->create('facture.pdf', 100, 'application/pdf');

        $this->post('/api/v1/documents/'.$documentId.'/pdf', [
            'file' => $file,
        ], $this->headers)->assertStatus(201);

        $this->assertDatabaseHas('pdf_archives', [
            'document_id' => $documentId,
            'mime' => 'application/pdf',
        ]);

        $this->get('/api/v1/documents/'.$documentId.'/pdf', $this->headers)
            ->assertOk()
            ->assertHeader('content-type', 'application/pdf');
    }

    private function createMaterial(string $name, int $total): string
    {
        $id = (string) Str::uuid();

        $this->push([
            [
                'op_id' => (string) Str::uuid(),
                'action' => 'upsert',
                'entity' => 'material',
                'entity_id' => $id,
                'client_updated_at' => now()->toIso8601String(),
                'payload' => [
                    'id' => $id,
                    'name' => $name,
                    'detail' => null,
                    'total_quantity' => $total,
                    'is_active' => true,
                ],
            ],
        ])->assertOk();

        return $id;
    }

    private function createInvoice(string $materialId, int $quantity, int $unitPrice): string
    {
        $documentId = (string) Str::uuid();
        $range = $this->postJson('/api/v1/number-ranges/allocate', [
            'document_type' => 'invoice',
            'request_id' => (string) Str::uuid(),
        ], $this->headers)->assertOk()->json('number_range');

        $payload = [
            'id' => $documentId,
            'type' => 'invoice',
            'number' => 'FAC-'.str_pad((string) $range['start'], 4, '0', STR_PAD_LEFT),
            'client_id' => null,
            'client_name' => 'Client test',
            'client_type' => 'individual',
            'client_ifu' => null,
            'client_phone' => null,
            'client_whatsapp' => null,
            'site' => 'Chantier',
            'departure_date' => now()->format('Y-m-d'),
            'planned_return_date' => now()->addDays(7)->format('Y-m-d'),
            'slab_date' => null,
            'transport' => null,
            'contract_enabled' => false,
            'contract_text' => null,
            'other_info' => null,
            'deposit' => 0,
            'discount' => 0,
            'status' => 'open',
            'valid_until' => null,
            'origin_document_id' => null,
            'created_by' => 'Armel',
            'created_at' => now()->toIso8601String(),
            'is_deleted' => false,
            'stock_to_verify' => false,
            'lines' => [[
                'id' => (string) Str::uuid(),
                'material_id' => $materialId,
                'designation' => 'Location',
                'detail' => null,
                'quantity' => $quantity,
                'price_mode' => 'unit',
                'unit_price' => $unitPrice,
                'days' => 0,
                'period_label' => null,
                'sold' => false,
            ]],
            'contacts' => [],
            'payments' => [],
            'returns' => [],
        ];

        $this->pushDocument($payload)->assertOk()->assertJsonPath('results.0.status', 'applied');

        return $documentId;
    }

    /**
     * @param  array<string, mixed>  $payload
     */
    private function pushDocument(array $payload, ?string $updatedAt = null): TestResponse
    {
        return $this->postJson('/api/v1/sync/push', [
            'schema_version' => 1,
            'device_id' => $this->headers['X-Device-Id'],
            'operations' => [[
                'op_id' => (string) Str::uuid(),
                'action' => 'upsert',
                'entity' => 'document',
                'entity_id' => $payload['id'],
                'client_updated_at' => $updatedAt ?? now()->toIso8601String(),
                'payload' => $payload,
            ]],
        ], $this->headers);
    }

    /**
     * @param  array<int, array<string, mixed>>  $operations
     */
    private function push(array $operations): TestResponse
    {
        return $this->postJson('/api/v1/sync/push', [
            'schema_version' => 1,
            'device_id' => $this->headers['X-Device-Id'],
            'operations' => $operations,
        ], $this->headers);
    }

    /**
     * @return array{deviceId: string, headers: array<string, string>}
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
            'headers' => [
                'Authorization' => 'Bearer '.$response->json('token'),
                'X-Device-Id' => $deviceId,
            ],
        ];

        if ($user->is($this->owner)) {
            $this->headers = $auth['headers'];
        }

        return $auth;
    }
}
