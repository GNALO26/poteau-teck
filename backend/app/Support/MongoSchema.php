<?php

namespace App\Support;

use Illuminate\Support\Facades\Schema;
use MongoDB\Laravel\Schema\Blueprint;

final class MongoSchema
{
    /**
     * Crée les index MongoDB (et donc les collections) de façon idempotente.
     */
    public static function ensure(): void
    {
        Schema::table('cities', function (Blueprint $table): void {
            $table->index('name');
        });

        Schema::table('company_settings', function (Blueprint $table): void {
            $table->index('server_revision');
        });

        Schema::table('devices', function (Blueprint $table): void {
            $table->index('last_user_id');
            $table->index('last_seen_at');
        });

        Schema::table('number_sequences', function (Blueprint $table): void {
            $table->unique('document_type');
        });

        Schema::table('number_ranges', function (Blueprint $table): void {
            $table->unique('request_id');
            $table->unique(['document_type', 'start_number']);
            $table->index(['device_id', 'document_type']);
        });

        Schema::table('materials', function (Blueprint $table): void {
            $table->index('city_id');
            $table->index('is_active');
            $table->index('server_revision');
            $table->index('deleted_at');
        });

        Schema::table('clients', function (Blueprint $table): void {
            $table->index('city_id');
            $table->index('phone');
            $table->index('name');
            $table->index('server_revision');
            $table->index('deleted_at');
        });

        Schema::table('notes', function (Blueprint $table): void {
            $table->index('city_id');
            $table->index('user_id');
            $table->index('note_created_at');
            $table->index('server_revision');
            $table->index('deleted_at');
        });

        Schema::table('documents', function (Blueprint $table): void {
            $table->unique(['type', 'number']);
            $table->unique(
                'origin_document_id',
                'documents_origin_invoice_unique',
                null,
                ['partialFilterExpression' => [
                    'type' => 'invoice',
                    'origin_document_id' => ['$type' => 'string'],
                ]],
            );
            $table->index('city_id');
            $table->index('number_range_id');
            $table->index('type');
            $table->index('status');
            $table->index('origin_document_id');
            $table->index('is_deleted');
            $table->index('stock_to_verify');
            $table->index('server_revision');
            $table->index('document_created_at');
            $table->index('departure_date');
            $table->index(['type', 'status', 'departure_date']);
        });

        Schema::table('document_lines', function (Blueprint $table): void {
            $table->index('document_id');
            $table->index('material_id');
        });

        Schema::table('document_contacts', function (Blueprint $table): void {
            $table->unique(['document_id', 'position']);
        });

        Schema::table('payments', function (Blueprint $table): void {
            $table->index(['document_id', 'paid_on']);
            $table->index('paid_on');
            $table->index('user_id');
        });

        Schema::table('line_returns', function (Blueprint $table): void {
            $table->index('document_id');
            $table->index('document_line_id');
        });

        Schema::table('revisions', function (Blueprint $table): void {
            $table->unique('revision');
            $table->index(['entity_type', 'entity_id', 'revision']);
            $table->index('operation_id');
            $table->index('changed_at');
        });

        Schema::table('sync_operations', function (Blueprint $table): void {
            $table->unique('op_id');
            $table->index('device_id');
            $table->index('user_id');
            $table->index(['device_id', 'received_at']);
            $table->index(['entity_type', 'entity_id']);
        });

        Schema::table('sync_conflicts', function (Blueprint $table): void {
            $table->index('document_id');
            $table->index('type');
            $table->index(['type', 'resolved_at']);
            $table->index('resolved_at');
            $table->index('detected_at');
        });

        Schema::table('audit_entries', function (Blueprint $table): void {
            $table->index('document_id');
            $table->index('user_id');
            $table->index('server_revision');
            $table->index('occurred_at');
        });

        Schema::table('stock_movements', function (Blueprint $table): void {
            $table->index('material_id');
            $table->index('document_id');
            $table->index('user_id');
            $table->index('server_revision');
        });

        Schema::table('pdf_archives', function (Blueprint $table): void {
            $table->unique(['document_id', 'sha256']);
            $table->index('document_id');
        });

        Schema::table('users', function (Blueprint $table): void {
            $table->index('role');
            $table->index('is_active');
            $table->index('server_revision');
        });

        Schema::table('personal_access_tokens', function (Blueprint $table): void {
            $table->unique('token');
            $table->index('device_id');
            $table->index('expires_at');
            $table->index(['tokenable_type', 'tokenable_id']);
        });

        Schema::table('counters', function (Blueprint $table): void {
            $table->index('seq');
        });

        Schema::table('sessions', function (Blueprint $table): void {
            $table->index('user_id');
            $table->index('last_activity');
        });
    }
}
