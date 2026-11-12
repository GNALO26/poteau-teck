<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('cities', function (Blueprint $table) {
            $table->uuid('id')->primary();
            $table->string('name');
            $table->timestamps();
        });

        Schema::create('company_settings', function (Blueprint $table) {
            $table->smallInteger('id')->primary()->default(1);
            $table->uuid('city_id')->nullable();
            $table->string('name')->default('ETS POTEAU TECK');
            $table->text('activities')->nullable();
            $table->text('address')->nullable();
            $table->string('phone1')->nullable();
            $table->string('phone2')->nullable();
            $table->string('email')->nullable();
            $table->string('rccm')->nullable();
            $table->string('ifu')->nullable();
            $table->text('footer_text')->nullable();
            $table->text('contract_text')->nullable();
            $table->longText('logo_base64')->nullable();
            $table->string('logo_file_name')->nullable();
            $table->bigInteger('accent_color_value')->default(4280248909);
            $table->string('owner_name')->nullable();
            $table->string('employee_name')->nullable();
            $table->timestampTz('client_updated_at', 6)->nullable();
            $table->uuid('origin_device_id')->nullable();
            $table->unsignedBigInteger('server_revision')->nullable()->index();
            $table->timestamps();
        });

        DB::statement('ALTER TABLE company_settings ADD CONSTRAINT company_settings_singleton CHECK (id = 1)');

        Schema::create('devices', function (Blueprint $table) {
            $table->uuid('id')->primary();
            $table->string('name')->nullable();
            $table->string('platform', 40)->nullable();
            $table->string('app_version', 40)->nullable();
            $table->uuid('last_user_id')->nullable()->index();
            $table->timestampTz('last_seen_at')->nullable();
            $table->timestampTz('revoked_at')->nullable();
            $table->timestamps();
        });

        Schema::create('number_sequences', function (Blueprint $table) {
            $table->string('document_type', 20)->primary();
            $table->string('prefix', 3);
            $table->unsignedBigInteger('last_allocated')->default(0);
            $table->timestamps();
        });

        Schema::create('number_ranges', function (Blueprint $table) {
            $table->uuid('id')->primary();
            $table->uuid('request_id')->unique();
            $table->string('document_type', 20)->index();
            $table->string('prefix', 3);
            $table->unsignedBigInteger('start_number');
            $table->unsignedBigInteger('end_number');
            $table->foreignUuid('device_id')->constrained('devices')->cascadeOnDelete();
            $table->string('status', 20)->default('active');
            $table->timestampTz('allocated_at')->useCurrent();
            $table->timestamps();

            $table->unique(['document_type', 'start_number']);
            $table->index(['device_id', 'document_type']);
        });

        DB::statement('ALTER TABLE number_ranges ADD CONSTRAINT number_ranges_start_end_check CHECK (start_number <= end_number)');

        Schema::create('materials', function (Blueprint $table) {
            $table->uuid('id')->primary();
            $table->uuid('city_id')->nullable()->index();
            $table->string('name');
            $table->text('detail')->nullable();
            $table->integer('total_quantity')->default(0);
            $table->boolean('is_active')->default(true)->index();
            $table->timestampTz('client_updated_at', 6)->nullable();
            $table->uuid('origin_device_id')->nullable();
            $table->unsignedBigInteger('server_revision')->nullable()->index();
            $table->timestampTz('deleted_at')->nullable();
            $table->timestamps();
        });

        Schema::create('clients', function (Blueprint $table) {
            $table->uuid('id')->primary();
            $table->uuid('city_id')->nullable()->index();
            $table->string('type', 20)->default('individual');
            $table->string('name');
            $table->string('ifu')->nullable();
            $table->string('phone')->nullable()->index();
            $table->string('whatsapp')->nullable();
            $table->timestampTz('client_updated_at', 6)->nullable();
            $table->uuid('origin_device_id')->nullable();
            $table->unsignedBigInteger('server_revision')->nullable()->index();
            $table->timestampTz('deleted_at')->nullable();
            $table->timestamps();

            $table->index('name');
        });

        Schema::create('notes', function (Blueprint $table) {
            $table->uuid('id')->primary();
            $table->uuid('city_id')->nullable()->index();
            $table->text('text');
            $table->string('author_name')->nullable();
            $table->string('author_role', 20)->default('owner');
            $table->uuid('user_id')->nullable()->index();
            $table->timestampTz('note_created_at');
            $table->timestampTz('client_updated_at', 6)->nullable();
            $table->uuid('origin_device_id')->nullable();
            $table->unsignedBigInteger('server_revision')->nullable()->index();
            $table->timestampTz('deleted_at')->nullable();
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('notes');
        Schema::dropIfExists('clients');
        Schema::dropIfExists('materials');
        Schema::dropIfExists('number_ranges');
        Schema::dropIfExists('number_sequences');
        Schema::dropIfExists('devices');
        Schema::dropIfExists('company_settings');
        Schema::dropIfExists('cities');
    }
};
