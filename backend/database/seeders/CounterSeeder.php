<?php

namespace Database\Seeders;

use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;

class CounterSeeder extends Seeder
{
    public function run(): void
    {
        if (! DB::table('counters')->where('_id', 'revisions')->exists()) {
            DB::table('counters')->insert(['_id' => 'revisions', 'seq' => 0]);
        }
    }
}
