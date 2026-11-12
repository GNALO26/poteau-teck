<?php

namespace Database\Seeders;

use App\Models\City;
use Illuminate\Database\Seeder;

class CitySeeder extends Seeder
{
    public function run(): void
    {
        City::query()->firstOrCreate(
            ['id' => config('poteau.default_city_id')],
            ['name' => 'Savè'],
        );
    }
}
