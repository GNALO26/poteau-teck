<?php

namespace App\Http\Controllers\Api\V1;

use App\Enums\RevisionChangeKind;
use App\Enums\SyncConflictType;
use App\Models\AuditEntry;
use App\Models\Document;
use App\Models\SyncConflict;
use App\Services\Sync\RevisionService;
use App\Support\ApiResponse;
use App\Support\DateCodec;
use App\Support\WireFormat;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;

class DocumentController
{
    public function __construct(private readonly RevisionService $revisions) {}

    public function index(Request $request): JsonResponse
    {
        Gate::authorize('viewAny', Document::class);

        $perPage = min(max((int) $request->input('per_page', 50), 1), 100);
        $includeDeleted = $request->boolean('include_deleted');

        if ($includeDeleted && ! $request->user()->isOwner()) {
            abort(403, 'Action réservée au propriétaire.');
        }

        $query = Document::query()->with(['lines', 'payments']);

        if (! $includeDeleted) {
            $query->where('is_deleted', false);
        }

        if (in_array($request->input('type'), ['invoice', 'quote'], true)) {
            $query->where('type', $request->input('type'));
        }

        if (in_array($request->input('status'), ['open', 'closed'], true)) {
            $query->where('status', $request->input('status'));
        }

        if ($request->filled('client_id')) {
            $query->where('client_id', $request->input('client_id'));
        }

        if ($request->filled('from')) {
            $query->where(
                'departure_date',
                '>=',
                DateCodec::parseDate((string) $request->input('from'))->startOfDay(),
            );
        }

        if ($request->filled('to')) {
            $query->where(
                'departure_date',
                '<=',
                DateCodec::parseDate((string) $request->input('to'))->endOfDay(),
            );
        }

        $search = trim((string) $request->input('search', ''));

        if ($search !== '') {
            $query->where(function ($query) use ($search): void {
                $query->where('number', 'ilike', '%'.$search.'%')
                    ->orWhere('client_name', 'ilike', '%'.$search.'%')
                    ->orWhere('site', 'ilike', '%'.$search.'%');
            });
        }

        $paginator = $query->orderByDesc('document_created_at')->paginate($perPage);

        return ApiResponse::paginated(
            $paginator,
            fn (Document $document): array => $this->summary($document),
        );
    }

    public function show(string $document): JsonResponse
    {
        $model = Document::query()
            ->with(['lines.returns', 'contacts', 'payments', 'returns'])
            ->findOrFail($document);

        Gate::authorize('view', $model);

        return response()->json(['document' => WireFormat::document($model)]);
    }

    public function audit(string $document): JsonResponse
    {
        $model = Document::query()->findOrFail($document);
        Gate::authorize('audit', $model);

        $entries = AuditEntry::query()
            ->where('document_id', $model->id)
            ->orderByDesc('occurred_at')
            ->get()
            ->map(fn (AuditEntry $entry): array => WireFormat::auditEntry($entry))
            ->values()
            ->all();

        return response()->json(['data' => $entries]);
    }

    public function verifyStock(Request $request, string $document): JsonResponse
    {
        $model = Document::query()->findOrFail($document);
        Gate::authorize('verifyStock', $model);

        $model->forceFill([
            'stock_to_verify' => false,
            'stock_verified_at' => now(),
            'stock_verified_by' => $request->user()->id,
            'client_updated_at' => now(),
            'origin_device_id' => null,
        ])->save();

        $revision = $this->revisions->next(
            'document',
            $model->id,
            null,
            RevisionChangeKind::Upsert,
        );

        $model->forceFill(['server_revision' => $revision])->save();

        SyncConflict::query()
            ->where('document_id', $model->id)
            ->where('type', SyncConflictType::Stock->value)
            ->whereNull('resolved_at')
            ->update([
                'resolved_at' => now(),
                'resolved_by' => $request->user()->id,
                'resolution_note' => 'Stock vérifié par le propriétaire.',
                'updated_at' => now(),
            ]);

        $model->refresh()->load(['lines.returns', 'contacts', 'payments', 'returns']);

        return response()->json(['document' => WireFormat::document($model)]);
    }

    /**
     * @return array<string, mixed>
     */
    private function summary(Document $document): array
    {
        $total = (int) $document->lines->sum('amount');
        $payable = max(0, $total - (int) $document->discount);
        $paid = (int) $document->payments->sum('amount');

        return [
            'id' => $document->id,
            'type' => $document->type->value,
            'number' => $document->number,
            'client_name' => $document->client_name,
            'site' => $document->site,
            'departure_date' => DateCodec::date($document->departure_date),
            'planned_return_date' => DateCodec::date($document->planned_return_date),
            'status' => $document->status->value,
            'is_deleted' => (bool) $document->is_deleted,
            'stock_to_verify' => (bool) $document->stock_to_verify,
            'total' => $total,
            'discount' => (int) $document->discount,
            'payable' => $payable,
            'paid' => $paid,
            'balance' => $payable - $paid,
        ];
    }
}
