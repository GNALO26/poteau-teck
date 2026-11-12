<?php

namespace App\Services\Sync;

use App\Enums\SyncOperationStatus;

final class SyncResult
{
    /**
     * @param  array<string, mixed>|null  $payload
     * @param  array<int, array<string, mixed>>  $warnings
     */
    public function __construct(
        public readonly SyncOperationStatus $status,
        public readonly int $revision,
        public readonly ?array $payload = null,
        public readonly ?string $message = null,
        public readonly ?string $errorCode = null,
        public readonly array $warnings = [],
    ) {
    }

    /**
     * @param  array<string, mixed>|null  $payload
     * @param  array<int, array<string, mixed>>  $warnings
     */
    public static function applied(
        int $revision,
        ?array $payload = null,
        array $warnings = [],
    ): self {
        return new self(SyncOperationStatus::Applied, $revision, $payload, warnings: $warnings);
    }

    /**
     * @param  array<string, mixed>|null  $payload
     * @param  array<int, array<string, mixed>>  $warnings
     */
    public static function conflict(
        int $revision,
        ?array $payload,
        string $message,
        string $errorCode,
        array $warnings = [],
    ): self {
        return new self(
            SyncOperationStatus::Conflict,
            $revision,
            $payload,
            $message,
            $errorCode,
            $warnings,
        );
    }

    public static function rejected(string $message, string $errorCode): self
    {
        return new self(
            SyncOperationStatus::Rejected,
            0,
            null,
            $message,
            $errorCode,
        );
    }

    /**
     * @return array<string, mixed>
     */
    public function toArray(): array
    {
        $result = [
            'status' => $this->status->value,
            'revision' => $this->revision,
        ];

        if ($this->payload !== null) {
            $result['payload'] = $this->payload;
        }

        if ($this->message !== null) {
            $result['message'] = $this->message;
        }

        if ($this->errorCode !== null) {
            $result['error_code'] = $this->errorCode;
        }

        if ($this->warnings !== []) {
            $result['warnings'] = $this->warnings;
        }

        return $result;
    }
}
