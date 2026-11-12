<?php

namespace Database\Seeders;

use App\Models\NumberSequence;
use Illuminate\Database\Seeder;

class NumberSequenceSeeder extends Seeder
{
    public function run(): void
    {
        NumberSequence::query()->firstOrCreate(
            ['document_type' => 'invoice'],
            ['prefix' => 'FAC', 'last_allocated' => 0],
        );

        NumberSequence::query()->firstOrCreate(
            ['document_type' => 'quote'],
            ['prefix' => 'DEV', 'last_allocated' => 0],
        );
    }
}
