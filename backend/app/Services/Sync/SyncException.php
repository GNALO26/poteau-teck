<?php

namespace App\Services\Sync;

use App\Enums\SyncOperationStatus;
use RuntimeException;

final class SyncException extends RuntimeException
{
    public function __construct(
        public readonly string $errorCode,
        string $message,
        public readonly SyncOperationStatus $status = SyncOperationStatus::Rejected,
    ) {
        parent::__construct($message);
    }
}
