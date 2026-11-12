<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('revisions', function (Blueprint $table) {
            $table->bigIncrements('id');
            $table->string('entity_type', 30)->index();
            $table->string('entity_id', 64)->index();
            $table->uuid('operation_id')->nullable()->index();
            $table->string('change_kind', 20);
            $table->timestampTz('changed_at')->useCurrent();

            $table->index(['entity_type', 'entity_id', 'id']);
        });

        Schema::create('sync_operations', function (Blueprint $table) {
            $table->uuid('op_id')->primary();
            $table->uuid('device_id')->index();
            $table->uuid('user_id')->nullable()->index();
            $table->string('entity_type', 30);
            $table->string('entity_id', 64);
            $table->string('action', 10);
            $table->timestampTz('client_updated_at', 6)->nullable();
            $table->string('payload_hash', 64);
            $table->string('status', 20);
            $table->unsignedBigInteger('result_revision')->nullable();
            $table->string('error_code', 50)->nullable();
            $table->jsonb('result_json')->nullable();
            $table->timestampTz('received_at')->useCurrent();
            $table->timestampTz('applied_at')->nullable();

            $table->index(['device_id', 'received_at']);
            $table->index(['entity_type', 'entity_id']);
        });

        Schema::create('sync_conflicts', function (Blueprint $table) {
            $table->uuid('id')->primary();
            $table->string('entity_type', 30);
            $table->string('entity_id', 64)->nullable();
            $table->uuid('document_id')->nullable();
            $table->string('type', 30)->index();
            $table->jsonb('details')->nullable();
            $table->timestampTz('detected_at')->useCurrent();
            $table->timestampTz('resolved_at')->nullable();
            $table->uuid('resolved_by')->nullable();
            $table->text('resolution_note')->nullable();
            $table->timestamps();

            $table->index('document_id');
            $table->index(['type', 'resolved_at']);
            $table->foreign('document_id')->references('id')->on('documents')->nullOnDelete();
        });

        Schema::create('audit_entries', function (Blueprint $table) {
            $table->uuid('id')->primary();
            $table->uuid('document_id')->nullable();
            $table->timestampTz('occurred_at');
            $table->string('user_name')->nullable();
            $table->uuid('user_id')->nullable()->index();
            $table->string('field')->nullable();
            $table->text('old_value')->nullable();
            $table->text('new_value')->nullable();
            $table->string('source', 10)->default('client');
            $table->uuid('origin_device_id')->nullable();
            $table->timestampTz('client_created_at')->nullable();
            $table->unsignedBigInteger('server_revision')->nullable()->index();
            $table->timestamps();

            $table->index('document_id');
            $table->foreign('document_id')->references('id')->on('documents')->nullOnDelete();
        });

        Schema::create('stock_movements', function (Blueprint $table) {
            $table->uuid('id')->primary();
            $table->uuid('material_id')->nullable();
            $table->string('type', 20);
            $table->integer('quantity');
            $table->uuid('document_id')->nullable();
            $table->string('document_number')->nullable();
            $table->timestampTz('occurred_at');
            $table->string('user_name')->nullable();
            $table->uuid('user_id')->nullable()->index();
            $table->uuid('origin_device_id')->nullable();
            $table->timestampTz('client_created_at')->nullable();
            $table->unsignedBigInteger('server_revision')->nullable()->index();
            $table->timestamps();

            $table->index('material_id');
            $table->index('document_id');
            $table->foreign('material_id')->references('id')->on('materials')->nullOnDelete();
            $table->foreign('document_id')->references('id')->on('documents')->nullOnDelete();
        });

        Schema::create('pdf_archives', function (Blueprint $table) {
            $table->uuid('id')->primary();
            $table->foreignUuid('document_id')->constrained('documents')->cascadeOnDelete();
            $table->unsignedBigInteger('document_revision')->nullable();
            $table->string('sha256', 64);
            $table->string('r2_key');
            $table->unsignedBigInteger('size');
            $table->string('mime', 50)->default('application/pdf');
            $table->uuid('uploaded_by')->nullable();
            $table->uuid('client_device_id')->nullable();
            $table->timestamps();

            $table->unique(['document_id', 'sha256']);
            $table->index('document_id');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('pdf_archives');
        Schema::dropIfExists('stock_movements');
        Schema::dropIfExists('audit_entries');
        Schema::dropIfExists('sync_conflicts');
        Schema::dropIfExists('sync_operations');
        Schema::dropIfExists('revisions');
    }
};
