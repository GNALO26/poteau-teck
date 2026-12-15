<?php

namespace Tests\Concerns;

use App\Support\MongoSchema;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

trait RefreshesMongoDatabase
{
    private static bool $mongoSchemaReady = false;

    protected function setUpRefreshesMongoDatabase(): void
    {
        if (! self::$mongoSchemaReady) {
            Schema::dropAllTables();
            MongoSchema::ensure();
            self::$mongoSchemaReady = true;
        }

        $database = DB::connection()->getDatabase();

        foreach ($database->listCollectionNames() as $name) {
            if (str_starts_with($name, 'system.')) {
                continue;
            }

            $database->getCollection($name)->deleteMany([]);
        }

        DB::table('counters')->insert(['_id' => 'revisions', 'seq' => 0]);
    }
}
