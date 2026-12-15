<?php

return [
    'business_timezone' => env('BUSINESS_TIMEZONE', 'Africa/Porto-Novo'),

    'code_min_length' => (int) env('CODE_MIN_LENGTH', 4),
    'code_max_length' => 8,
    'allow_code_reset' => (bool) env('ALLOW_CODE_RESET', true),
    'default_owner_code' => (string) env('INITIAL_OWNER_CODE', '1234'),
    'default_employee_code' => (string) env('INITIAL_EMPLOYEE_CODE', '5678'),

    // Utilisés au premier seed uniquement. Le compte employé initial est
    // facultatif : en production, le propriétaire crée ses employés depuis
    // l'application (Paramètres → Codes d'accès).
    'seed_owner_code' => env('INITIAL_OWNER_CODE'),
    'seed_owner_name' => (string) env('INITIAL_OWNER_NAME', 'Armel'),
    'seed_employee_code' => env('INITIAL_EMPLOYEE_CODE'),
    'seed_employee_name' => (string) env('INITIAL_EMPLOYEE_NAME', 'Employé'),

    'token_expiration_minutes' => env('SANCTUM_TOKEN_EXPIRATION') !== null
        && env('SANCTUM_TOKEN_EXPIRATION') !== ''
        ? (int) env('SANCTUM_TOKEN_EXPIRATION')
        : null,

    'number_range_size' => 200,
    'number_range_low_threshold' => 20,

    'sync_max_operations' => 100,
    'pull_default_limit' => 200,
    'pull_max_limit' => 500,
    'clock_skew_hours' => 24,

    'default_city_id' => '00000000-0000-0000-0000-000000000001',

    'pdf_disk' => env('PDF_DISK', 'local'),
    'pdf_max_kb' => 10240,
];
