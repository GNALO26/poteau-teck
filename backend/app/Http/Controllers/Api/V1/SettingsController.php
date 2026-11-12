<?php

namespace App\Http\Controllers\Api\V1;

use App\Models\CompanySettings;
use App\Support\WireFormat;
use Illuminate\Http\JsonResponse;

class SettingsController
{
    public function show(): JsonResponse
    {
        return response()->json([
            'settings' => WireFormat::companySettings(CompanySettings::current()),
        ]);
    }
}
