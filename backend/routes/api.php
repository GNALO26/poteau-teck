<?php

use App\Http\Controllers\Api\V1\AuthController;
use App\Http\Controllers\Api\V1\BilanController;
use App\Http\Controllers\Api\V1\ClientController;
use App\Http\Controllers\Api\V1\ConflictController;
use App\Http\Controllers\Api\V1\DocumentController;
use App\Http\Controllers\Api\V1\DocumentPdfController;
use App\Http\Controllers\Api\V1\HealthController;
use App\Http\Controllers\Api\V1\MaterialController;
use App\Http\Controllers\Api\V1\NoteController;
use App\Http\Controllers\Api\V1\NumberRangeController;
use App\Http\Controllers\Api\V1\SettingsController;
use App\Http\Controllers\Api\V1\StockController;
use App\Http\Controllers\Api\V1\SyncController;
use App\Http\Controllers\Api\V1\UserController;
use Illuminate\Support\Facades\Route;

Route::prefix('v1')->group(function (): void {
    Route::get('health', [HealthController::class, 'index']);

    Route::post('auth/login', [AuthController::class, 'login'])
        ->middleware('throttle:login');

    Route::middleware(['auth:sanctum', 'device'])->group(function (): void {
        Route::post('auth/logout', [AuthController::class, 'logout']);
        Route::get('auth/me', [AuthController::class, 'me']);
        Route::get('auth/credentials', [AuthController::class, 'credentials']);
        Route::put('auth/codes', [AuthController::class, 'updateCodes']);
        Route::post('auth/codes/reset', [AuthController::class, 'resetCodes']);

        Route::get('auth/devices', [AuthController::class, 'devices']);
        Route::delete('auth/devices/{device}', [AuthController::class, 'destroyDevice']);

        Route::get('users', [UserController::class, 'index']);
        Route::post('users', [UserController::class, 'store']);
        Route::patch('users/{user}', [UserController::class, 'update']);
        Route::put('users/{user}/code', [UserController::class, 'updateCode']);

        Route::post('sync/push', [SyncController::class, 'push'])
            ->middleware('throttle:sync');
        Route::get('sync/pull', [SyncController::class, 'pull']);
        Route::get('sync/state', [SyncController::class, 'state']);
        Route::post('sync/preflight', [SyncController::class, 'preflight']);

        Route::post('number-ranges/allocate', [NumberRangeController::class, 'allocate']);
        Route::get('number-ranges', [NumberRangeController::class, 'index']);

        Route::get('settings', [SettingsController::class, 'show']);

        Route::get('materials', [MaterialController::class, 'index']);
        Route::get('materials/{material}', [MaterialController::class, 'show']);

        Route::get('clients', [ClientController::class, 'index']);
        Route::get('clients/{client}', [ClientController::class, 'show']);

        Route::get('documents', [DocumentController::class, 'index']);
        Route::get('documents/{document}', [DocumentController::class, 'show']);
        Route::get('documents/{document}/audit', [DocumentController::class, 'audit']);
        Route::post('documents/{document}/verify-stock', [DocumentController::class, 'verifyStock']);
        Route::post('documents/{document}/pdf', [DocumentPdfController::class, 'store']);
        Route::get('documents/{document}/pdf', [DocumentPdfController::class, 'show']);

        Route::get('notes', [NoteController::class, 'index']);
        Route::get('notes/{note}', [NoteController::class, 'show']);

        Route::get('stock', [StockController::class, 'index']);
        Route::get('bilans', [BilanController::class, 'index']);

        Route::get('conflicts', [ConflictController::class, 'index']);
        Route::post('conflicts/{conflict}/resolve', [ConflictController::class, 'resolve']);
    });
});
