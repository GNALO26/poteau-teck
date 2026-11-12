<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;

#[Fillable([
    'id',
    'city_id',
    'name',
    'activities',
    'address',
    'phone1',
    'phone2',
    'email',
    'rccm',
    'ifu',
    'footer_text',
    'contract_text',
    'logo_base64',
    'logo_file_name',
    'accent_color_value',
    'owner_name',
    'employee_name',
    'client_updated_at',
    'origin_device_id',
    'server_revision',
])]
class CompanySettings extends Model
{
    protected $table = 'company_settings';

    protected $primaryKey = 'id';

    public $incrementing = false;

    protected $keyType = 'int';

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'id' => 'integer',
            'accent_color_value' => 'integer',
            'client_updated_at' => 'datetime',
            'server_revision' => 'integer',
        ];
    }

    public static function current(): self
    {
        return self::query()->firstOrCreate(['id' => 1]);
    }
}
