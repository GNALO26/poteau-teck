<?php

declare(strict_types=1);
use MongoDB\Driver\Command;
use MongoDB\Driver\Manager;

$uri = $argv[1] ?? 'mongodb://127.0.0.1:27018/?directConnection=true';
$manager = new Manager($uri);

try {
    $manager->executeCommand('admin', new Command([
        'replSetInitiate' => [
            '_id' => 'rs0',
            'members' => [
                ['_id' => 0, 'host' => '127.0.0.1:27018'],
            ],
        ],
    ]));
    echo "Replica set initiated\n";
} catch (Throwable $exception) {
    echo 'Init: '.$exception->getMessage()."\n";
}

for ($attempt = 0; $attempt < 40; $attempt++) {
    try {
        $result = $manager->executeCommand('admin', new Command(['hello' => 1]))
            ->toArray()[0];

        if (! empty($result->isWritablePrimary)) {
            echo "Primary ready\n";
            exit(0);
        }
    } catch (Throwable $exception) {
        // Le serveur n'est pas encore prêt.
    }

    usleep(500_000);
}

echo "Primary not ready\n";
exit(1);
