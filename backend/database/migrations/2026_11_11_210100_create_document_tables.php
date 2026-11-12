<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('documents', function (Blueprint $table) {
            $table->uuid('id')->primary();
            $table->uuid('city_id')->nullable()->index();
            $table->string('type', 20)->index();
            $table->string('number');
            $table->unsignedBigInteger('number_value')->nullable();
            $table->uuid('number_range_id')->nullable()->index();
            $table->uuid('client_id')->nullable();
            $table->string('client_name')->nullable();
            $table->string('client_type', 20)->nullable();
            $table->string('client_ifu')->nullable();
            $table->string('client_phone')->nullable();
            $table->string('client_whatsapp')->nullable();
            $table->text('site')->nullable();
            $table->date('departure_date');
            $table->date('planned_return_date');
            $table->date('slab_date')->nullable();
            $table->text('transport')->nullable();
            $table->boolean('contract_enabled')->default(false);
            $table->text('contract_text')->nullable();
            $table->text('other_info')->nullable();
            $table->bigInteger('deposit')->default(0);
            $table->bigInteger('discount')->default(0);
            $table->string('status', 20)->default('open')->index();
            $table->date('valid_until')->nullable();
            $table->uuid('origin_document_id')->nullable()->index();
            $table->string('created_by')->nullable();
            $table->uuid('created_by_user_id')->nullable();
            $table->timestampTz('document_created_at');
            $table->timestampTz('closed_at')->nullable();
            $table->boolean('is_deleted')->default(false)->index();
            $table->timestampTz('deleted_at')->nullable();
            $table->boolean('stock_to_verify')->default(false)->index();
            $table->timestampTz('stock_verified_at')->nullable();
            $table->uuid('stock_verified_by')->nullable();
            $table->timestampTz('client_updated_at', 6)->nullable();
            $table->uuid('origin_device_id')->nullable();
            $table->unsignedBigInteger('server_revision')->nullable()->index();
            $table->timestamps();

            $table->unique(['type', 'number']);
            $table->index(['type', 'status', 'departure_date']);
            $table->foreign('client_id')->references('id')->on('clients')->nullOnDelete();
            $table->foreign('number_range_id')->references('id')->on('number_ranges')->nullOnDelete();
            $table->foreign('created_by_user_id')->references('id')->on('users')->nullOnDelete();
        });

        DB::statement(
            "CREATE UNIQUE INDEX documents_origin_invoice_unique
             ON documents (origin_document_id)
             WHERE type = 'invoice' AND origin_document_id IS NOT NULL"
        );

        Schema::create('document_lines', function (Blueprint $table) {
            $table->uuid('id')->primary();
            $table->foreignUuid('document_id')->constrained('documents')->cascadeOnDelete();
            $table->uuid('material_id')->nullable();
            $table->string('designation');
            $table->text('detail')->nullable();
            $table->integer('quantity');
            $table->string('price_mode', 20);
            $table->bigInteger('unit_price');
            $table->integer('days')->default(0);
            $table->string('period_label')->nullable();
            $table->boolean('sold')->default(false);
            $table->bigInteger('amount')->default(0);
            $table->integer('position')->default(0);
            $table->timestamps();

            $table->index('document_id');
            $table->index('material_id');
            $table->foreign('material_id')->references('id')->on('materials')->nullOnDelete();
        });

        Schema::create('document_contacts', function (Blueprint $table) {
            $table->bigIncrements('id');
            $table->foreignUuid('document_id')->constrained('documents')->cascadeOnDelete();
            $table->integer('position')->default(0);
            $table->string('role')->nullable();
            $table->string('name')->nullable();
            $table->string('phone')->nullable();
            $table->timestamps();

            $table->unique(['document_id', 'position']);
        });

        Schema::create('payments', function (Blueprint $table) {
            $table->uuid('id')->primary();
            $table->foreignUuid('document_id')->constrained('documents')->cascadeOnDelete();
            $table->bigInteger('amount');
            $table->date('paid_on');
            $table->string('user_name')->nullable();
            $table->uuid('user_id')->nullable()->index();
            $table->uuid('origin_device_id')->nullable();
            $table->timestampTz('client_created_at')->nullable();
            $table->timestamps();

            $table->index(['document_id', 'paid_on']);
        });

        Schema::create('line_returns', function (Blueprint $table) {
            $table->uuid('id')->primary();
            $table->foreignUuid('document_id')->constrained('documents')->cascadeOnDelete();
            $table->foreignUuid('document_line_id')->constrained('document_lines')->cascadeOnDelete();
            $table->integer('quantity');
            $table->date('returned_on');
            $table->string('user_name')->nullable();
            $table->uuid('user_id')->nullable()->index();
            $table->uuid('origin_device_id')->nullable();
            $table->timestampTz('client_created_at')->nullable();
            $table->timestamps();

            $table->index('document_id');
            $table->index('document_line_id');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('line_returns');
        Schema::dropIfExists('payments');
        Schema::dropIfExists('document_contacts');
        Schema::dropIfExists('document_lines');
        Schema::dropIfExists('documents');
    }
};
