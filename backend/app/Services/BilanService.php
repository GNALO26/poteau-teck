<?php

namespace App\Services;

use App\Enums\DocumentType;
use App\Models\Document;
use App\Models\Payment;
use App\Support\DateCodec;
use Carbon\CarbonImmutable;

final class BilanService
{
    /**
     * @return array<string, mixed>
     */
    public function compute(string $from, string $to): array
    {
        $start = DateCodec::parseDate($from)->startOfDay();
        $end = DateCodec::parseDate($to)->startOfDay();

        $invoices = Document::query()
            ->where('type', DocumentType::Invoice->value)
            ->whereBetween('departure_date', [$start, $end])
            ->with(['lines', 'payments'])
            ->orderBy('departure_date')
            ->orderBy('number')
            ->get();

        $billed = 0;
        $outstanding = 0;
        $byMaterial = [];
        $invoiceRows = [];

        foreach ($invoices as $invoice) {
            $total = (int) $invoice->lines->sum('amount');
            $payable = max(0, $total - (int) $invoice->discount);
            $paid = (int) $invoice->payments->sum('amount');
            $balance = $payable - $paid;

            $billed += $payable;
            $outstanding += max(0, $balance);

            foreach ($invoice->lines as $line) {
                $label = trim((string) $line->designation) ?: 'Sans désignation';
                $byMaterial[$label] = (int) ($byMaterial[$label] ?? 0) + (int) $line->amount;
            }

            $invoiceRows[] = [
                'id' => $invoice->id,
                'number' => $invoice->number,
                'client_name' => $invoice->client_name,
                'departure_date' => DateCodec::date($invoice->departure_date),
                'total' => $total,
                'discount' => (int) $invoice->discount,
                'payable' => $payable,
                'paid' => $paid,
                'balance' => $balance,
                'is_deleted' => (bool) $invoice->is_deleted,
            ];
        }

        $payments = Payment::query()
            ->whereBetween('paid_on', [$start, $end])
            ->with('document')
            ->orderByDesc('paid_on')
            ->get();

        $received = (int) $payments->sum('amount');

        $paymentRows = $payments->map(fn (Payment $payment): array => [
            'id' => $payment->id,
            'document_id' => $payment->document_id,
            'document_number' => $payment->document?->number,
            'client_name' => $payment->document?->client_name,
            'amount' => (int) $payment->amount,
            'date' => DateCodec::date($payment->paid_on),
        ])->values()->all();

        arsort($byMaterial);

        return [
            'from' => $start->toDateString(),
            'to' => $end->toDateString(),
            'billed' => $billed,
            'received' => $received,
            'outstanding' => $outstanding,
            'by_material' => collect($byMaterial)
                ->map(fn (int $amount, string $label): array => [
                    'designation' => $label,
                    'amount' => $amount,
                ])
                ->values()
                ->all(),
            'invoices' => $invoiceRows,
            'payments' => $paymentRows,
        ];
    }
}
