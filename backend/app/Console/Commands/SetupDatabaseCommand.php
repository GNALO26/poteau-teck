<?php

namespace App\Console\Commands;

use App\Support\MongoSchema;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;

class SetupDatabaseCommand extends Command
{
    /**
     * The name and signature of the console command.
     *
     * @var string
     */
    protected $signature = 'poteau:setup
        {--fresh : Supprime toute la base avant de recréer les index et les données}
        {--no-seed : Crée seulement les index sans lancer les seeders}';

    /**
     * The console command description.
     *
     * @var string
     */
    protected $description = 'Crée les collections/index MongoDB et initialise les données de base';

    public function handle(): int
    {
        if ($this->option('fresh')) {
            DB::connection()->getDatabase()->drop();
            $this->warn('Base MongoDB supprimée.');
        }

        MongoSchema::ensure();
        $this->info('Index MongoDB vérifiés.');

        if (! $this->option('no-seed')) {
            $this->call('db:seed', ['--force' => true]);
            $this->info('Données initiales vérifiées.');
        }

        return self::SUCCESS;
    }
}
