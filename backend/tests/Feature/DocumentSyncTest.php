<?php

namespace Tests\Feature;

use App\Models\Document;
use App\Models\LineReturn;
use App\Models\Payment;
use App\Models\User;
use App\Services\StockService;
use Database\Seeders\RolePermissionSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Str;
use Illuminate\Testing\TestResponse;
use Tests\TestCase;

class DocumentSyncTest extends TestCase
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

    public function test_invoice_with_three_price_modes_updates_stock_and_pull(): void
    {
        $materialA = $this->createMaterial('Chandelle 3,20 m', 100);
        $materialB = $this->createMaterial('Planche 30 cm', 100);
        $materialC = $this->createMaterial('Transport', 100);

        $range = $this->allocateRange('invoice');
        $documentId = (string) Str::uuid();

        $payload = $this->invoicePayload(
            $documentId,
            $this->number('FAC', $range['start']),
            [
                $this->line($materialA, 'Chandelle 3,20 m', 2, 'day', 5000, 4),
                $this->line($materialB, 'Planche 30 cm', 100, 'unit', 800),
                $this->line($materialC, 'Transport', 30, 'fixed', 10000),
            ],
        );

        $this->pushDocument($payload)
            ->assertOk()
            ->assertJsonPath('results.0.status', 'applied');

        $document = Document::query()->find($documentId);
        $this->assertNotNull($document);
        $this->assertCount(3, $document->lines);

        $amounts = $document->lines()->orderBy('position')->pluck('amount')->all();
        $this->assertSame([40000, 80000, 10000], $amounts);

        $levels = collect(app(StockService::class)->levels())->keyBy('material_id');
        $this->assertSame(98, $levels[$materialA]['available']);
        $this->assertSame(0, $levels[$materialB]['available']);
        $this->assertSame(70, $levels[$materialC]['available']);

        $pull = $this->getJson('/api/v1/sync/pull?cursor=0&limit=200', $this->headers)
            ->assertOk();
        $documentChange = collect($pull->json('changes'))->firstWhere('entity', 'document');

        $this->assertNotNull($documentChange);
        $this->assertSame($this->number('FAC', $range['start']), $documentChange['data']['number']);
        $this->assertCount(3, $documentChange['data']['lines']);
    }

    public function test_quote_never_affects_stock(): void
    {
        $material = $this->createMaterial('Planche 30 cm', 10);
        $range = $this->allocateRange('quote');
        $documentId = (string) Str::uuid();

        $payload = $this->invoicePayload(
            $documentId,
            $this->number('DEV', $range['start']),
            [$this->line($material, 'Planche 30 cm', 5, 'unit', 1000)],
            ['type' => 'quote'],
        );

        $this->pushDocument($payload)->assertOk()->assertJsonPath('results.0.status', 'applied');

        $levels = collect(app(StockService::class)->levels())->keyBy('material_id');
        $this->assertSame(10, $levels[$material]['available']);
        $this->assertSame('quote', Document::query()->find($documentId)?->type->value);
    }

    public function test_insufficient_stock_is_accepted_and_flagged(): void
    {
        $material = $this->createMaterial('Planche rare', 1);
        $range = $this->allocateRange('invoice');
        $documentId = (string) Str::uuid();

        $payload = $this->invoicePayload(
            $documentId,
            $this->number('FAC', $range['start']),
            [$this->line($material, 'Planche rare', 2, 'unit', 5000)],
        );

        $this->pushDocument($payload)
            ->assertOk()
            ->assertJsonPath('results.0.status', 'applied')
            ->assertJsonPath('results.0.payload.stock_to_verify', true);

        $this->assertDatabaseHas('documents', [
            'id' => $documentId,
            'stock_to_verify' => true,
        ]);

        $this->assertDatabaseHas('sync_conflicts', [
            'document_id' => $documentId,
            'type' => 'stock',
        ]);

        $this->assertSame(-1, app(StockService::class)->rawAvailableFor($material));
    }

    public function test_payment_is_append_only_even_when_a_stale_document_arrives(): void
    {
        $material = $this->createMaterial('Chandelle', 10);
        $range = $this->allocateRange('invoice');
        $documentId = (string) Str::uuid();
        $line = $this->line($material, 'Chandelle', 1, 'unit', 10000);

        $payload = $this->invoicePayload(
            $documentId,
            $this->number('FAC', $range['start']),
            [$line],
        );

        $this->pushDocument($payload)->assertOk()->assertJsonPath('results.0.status', 'applied');

        $paymentId = (string) Str::uuid();
        $withPayment = $payload;
        $withPayment['payments'] = [[
            'id' => $paymentId,
            'amount' => 5000,
            'date' => now()->format('Y-m-d'),
            'user_name' => 'Armel',
        ]];

        $this->pushDocument($withPayment, updatedAt: now()->addMinute()->toIso8601String())
            ->assertOk()
            ->assertJsonPath('results.0.status', 'applied');

        $this->assertDatabaseHas('payments', ['id' => $paymentId, 'document_id' => $documentId]);

        $this->pushDocument($payload, updatedAt: now()->subMinute()->toIso8601String())
            ->assertOk()
            ->assertJsonPath('results.0.status', 'conflict')
            ->assertJsonPath('results.0.payload.payments.0.id', $paymentId);

        $this->assertDatabaseHas('payments', ['id' => $paymentId, 'document_id' => $documentId]);
        $this->assertSame(1, Payment::query()->count());
    }

    public function test_return_then_close_then_soft_delete(): void
    {
        $material = $this->createMaterial('Chandelle', 10);
        $range = $this->allocateRange('invoice');
        $documentId = (string) Str::uuid();
        $line = $this->line($material, 'Chandelle', 2, 'unit', 5000);

        $payload = $this->invoicePayload(
            $documentId,
            $this->number('FAC', $range['start']),
            [$line],
        );

        $this->pushDocument($payload)->assertOk();

        $paymentId = (string) Str::uuid();
        $withPayment = $payload;
        $withPayment['payments'] = [[
            'id' => $paymentId,
            'amount' => 10000,
            'date' => now()->format('Y-m-d'),
            'user_name' => 'Armel',
        ]];

        $this->pushDocument($withPayment, updatedAt: now()->addMinute()->toIso8601String())
            ->assertOk()
            ->assertJsonPath('results.0.status', 'applied');

        $returnId = (string) Str::uuid();
        $withReturn = $withPayment;
        $withReturn['returns'] = [[
            'id' => $returnId,
            'line_id' => $line['id'],
            'quantity' => 2,
            'date' => now()->format('Y-m-d'),
            'user_name' => 'Armel',
        ]];

        $this->pushDocument($withReturn, updatedAt: now()->addMinutes(2)->toIso8601String())
            ->assertOk()
            ->assertJsonPath('results.0.status', 'applied');

        $this->assertDatabaseHas('line_returns', ['id' => $returnId, 'document_id' => $documentId]);
        $this->assertSame(10, app(StockService::class)->rawAvailableFor($material));

        $closed = $withReturn;
        $closed['status'] = 'closed';

        $this->pushDocument($closed, updatedAt: now()->addMinutes(3)->toIso8601String())
            ->assertOk()
            ->assertJsonPath('results.0.status', 'applied');

        $this->assertDatabaseHas('documents', [
            'id' => $documentId,
            'status' => 'closed',
        ]);
        $this->assertNotNull(Document::query()->find($documentId)?->closed_at);

        $afterClose = $closed;
        $afterClose['payments'][] = [
            'id' => (string) Str::uuid(),
            'amount' => 1000,
            'date' => now()->format('Y-m-d'),
            'user_name' => 'Armel',
        ];

        $this->pushDocument($afterClose, updatedAt: now()->addMinutes(4)->toIso8601String())
            ->assertOk()
            ->assertJsonPath('results.0.status', 'conflict')
            ->assertJsonPath('results.0.error_code', 'DOCUMENT_CLOSED');

        $this->assertSame(1, Payment::query()->count());

        $this->pushDocument($closed, action: 'delete', updatedAt: now()->addMinutes(5)->toIso8601String())
            ->assertOk()
            ->assertJsonPath('results.0.status', 'applied');

        $this->assertDatabaseHas('documents', [
            'id' => $documentId,
            'is_deleted' => true,
        ]);
    }

    public function test_number_duplicate_and_out_of_range_are_rejected(): void
    {
        $material = $this->createMaterial('Planche', 50);
        $range = $this->allocateRange('invoice');
        $number = $this->number('FAC', $range['start']);

        $first = $this->invoicePayload(
            (string) Str::uuid(),
            $number,
            [$this->line($material, 'Planche', 1, 'unit', 1000)],
        );

        $this->pushDocument($first)->assertOk()->assertJsonPath('results.0.status', 'applied');

        $duplicate = $this->invoicePayload(
            (string) Str::uuid(),
            $number,
            [$this->line($material, 'Planche', 1, 'unit', 1000)],
        );

        $this->pushDocument($duplicate)
            ->assertOk()
            ->assertJsonPath('results.0.status', 'conflict')
            ->assertJsonPath('results.0.error_code', 'NUMBER_DUPLICATE');

        $this->assertDatabaseHas('sync_conflicts', [
            'type' => 'number_duplicate',
        ]);

        $outOfRange = $this->invoicePayload(
            (string) Str::uuid(),
            'FAC-9999',
            [$this->line($material, 'Planche', 1, 'unit', 1000)],
        );

        $this->pushDocument($outOfRange)
            ->assertOk()
            ->assertJsonPath('results.0.status', 'conflict')
            ->assertJsonPath('results.0.error_code', 'NUMBER_NOT_IN_RANGE');
    }

    public function test_quote_can_only_be_transformed_into_one_invoice(): void
    {
        $material = $this->createMaterial('Planche', 50);
        $quoteRange = $this->allocateRange('quote');
        $quoteId = (string) Str::uuid();

        $quote = $this->invoicePayload(
            $quoteId,
            $this->number('DEV', $quoteRange['start']),
            [$this->line($material, 'Planche', 1, 'unit', 1000)],
            ['type' => 'quote'],
        );

        $this->pushDocument($quote)->assertOk()->assertJsonPath('results.0.status', 'applied');

        $invoiceRange = $this->allocateRange('invoice');

        $firstInvoice = $this->invoicePayload(
            (string) Str::uuid(),
            $this->number('FAC', $invoiceRange['start']),
            [$this->line($material, 'Planche', 1, 'unit', 1000)],
            ['origin_document_id' => $quoteId],
        );

        $this->pushDocument($firstInvoice)->assertOk()->assertJsonPath('results.0.status', 'applied');

        $secondInvoice = $this->invoicePayload(
            (string) Str::uuid(),
            $this->number('FAC', $invoiceRange['start'] + 1),
            [$this->line($material, 'Planche', 1, 'unit', 1000)],
            ['origin_document_id' => $quoteId],
        );

        $this->pushDocument($secondInvoice)
            ->assertOk()
            ->assertJsonPath('results.0.status', 'conflict')
            ->assertJsonPath('results.0.error_code', 'ORIGIN_DUPLICATE');
    }

    public function test_bootstrap_accepts_legacy_numbers_and_ranges_start_above_them(): void
    {
        $material = $this->createMaterial('Planche', 20);
        $documentId = (string) Str::uuid();

        $payload = $this->invoicePayload(
            $documentId,
            'FAC-0500',
            [$this->line($material, 'Planche', 1, 'unit', 1000)],
        );

        $this->pushDocument($payload, bootstrap: true)
            ->assertOk()
            ->assertJsonPath('results.0.status', 'applied');

        $this->assertDatabaseHas('documents', [
            'id' => $documentId,
            'number' => 'FAC-0500',
        ]);

        $range = $this->allocateRange('invoice');
        $this->assertSame(501, $range['start']);
    }

    public function test_employee_can_create_a_document_but_cannot_delete_it(): void
    {
        $material = $this->createMaterial('Planche', 50);
        $employee = User::factory()->employee()->withCode('654321')->create();
        $employeeAuth = $this->loginAs($employee, '654321');

        $range = $this->allocateRange('invoice', $employeeAuth['headers']);
        $documentId = (string) Str::uuid();

        $payload = $this->invoicePayload(
            $documentId,
            $this->number('FAC', $range['start']),
            [$this->line($material, 'Planche', 1, 'unit', 1000)],
        );

        $this->pushDocument($payload, headers: $employeeAuth['headers'])
            ->assertOk()
            ->assertJsonPath('results.0.status', 'applied');

        $this->pushDocument(
            $payload,
            action: 'delete',
            headers: $employeeAuth['headers'],
            updatedAt: now()->addMinute()->toIso8601String(),
        )
            ->assertOk()
            ->assertJsonPath('results.0.status', 'rejected')
            ->assertJsonPath('results.0.error_code', 'OWNER_ONLY');
    }

    /**
     * @param  array<int, array<string, mixed>>  $lines
     * @param  array<string, mixed>  $overrides
     * @return array<string, mixed>
     */
    private function invoicePayload(
        string $id,
        string $number,
        array $lines,
        array $overrides = [],
    ): array {
        return array_merge([
            'id' => $id,
            'type' => 'invoice',
            'number' => $number,
            'client_id' => null,
            'client_name' => 'Client test',
            'client_type' => 'individual',
            'client_ifu' => null,
            'client_phone' => '+229 97000000',
            'client_whatsapp' => null,
            'site' => 'Chantier test',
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
            'lines' => $lines,
            'contacts' => [],
            'payments' => [],
            'returns' => [],
        ], $overrides);
    }

    /**
     * @return array<string, mixed>
     */
    private function line(
        string $materialId,
        string $designation,
        int $quantity,
        string $mode,
        int $unitPrice,
        int $days = 0,
        bool $sold = false,
    ): array {
        return [
            'id' => (string) Str::uuid(),
            'material_id' => $materialId,
            'designation' => $designation,
            'detail' => null,
            'quantity' => $quantity,
            'price_mode' => $mode,
            'unit_price' => $unitPrice,
            'days' => $days,
            'period_label' => null,
            'sold' => $sold,
        ];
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
        ])->assertOk()->assertJsonPath('results.0.status', 'applied');

        return $id;
    }

    /**
     * @param  array<string, string>|null  $headers
     * @return array{start: int, end: int}
     */
    private function allocateRange(string $type, ?array $headers = null): array
    {
        $headers ??= $this->headers;

        $response = $this->postJson('/api/v1/number-ranges/allocate', [
            'document_type' => $type,
            'request_id' => (string) Str::uuid(),
        ], $headers)->assertOk();

        return [
            'start' => (int) $response->json('number_range.start'),
            'end' => (int) $response->json('number_range.end'),
        ];
    }

    private function number(string $prefix, int $value): string
    {
        return $prefix.'-'.str_pad((string) $value, 4, '0', STR_PAD_LEFT);
    }

    /**
     * @param  array<string, mixed>  $payload
     * @param  array<string, string>|null  $headers
     */
    private function pushDocument(
        array $payload,
        string $action = 'upsert',
        ?string $updatedAt = null,
        ?array $headers = null,
        bool $bootstrap = false,
    ): TestResponse {
        $headers ??= $this->headers;

        return $this->postJson('/api/v1/sync/push', [
            'schema_version' => 1,
            'device_id' => $headers['X-Device-Id'],
            'bootstrap' => $bootstrap,
            'operations' => [[
                'op_id' => (string) Str::uuid(),
                'action' => $action,
                'entity' => 'document',
                'entity_id' => $payload['id'],
                'client_updated_at' => $updatedAt ?? now()->toIso8601String(),
                'payload' => $payload,
            ]],
        ], $headers);
    }

    /**
     * @param  array<int, array<string, mixed>>  $operations
     * @param  array<string, string>|null  $headers
     */
    private function push(array $operations, ?array $headers = null): TestResponse
    {
        $headers ??= $this->headers;

        return $this->postJson('/api/v1/sync/push', [
            'schema_version' => 1,
            'device_id' => $headers['X-Device-Id'],
            'operations' => $operations,
        ], $headers);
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

        if ($user->is($this->owner)) {
            $this->headers = $auth['headers'];
        }

        return $auth;
    }
}
