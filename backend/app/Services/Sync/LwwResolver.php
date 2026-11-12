<?php

namespace App\Services\Sync;

use App\Support\DateCodec;
use Carbon\CarbonImmutable;
use Carbon\CarbonInterface;

final class LwwResolver
{
    /**
     * @return array{0: CarbonImmutable|null, 1: bool}
     */
    public function parseIncoming(?string $raw): array
    {
        if ($raw === null || $raw === '') {
            return [null, false];
        }

        $date = DateCodec::parseTimestamp($raw);
        $limit = CarbonImmutable::now()->addHours(
            (int) config('poteau.clock_skew_hours')
        );

        if ($date->greaterThan($limit)) {
            return [$limit, true];
        }

        return [$date, false];
    }

    public function incomingWins(
        ?CarbonInterface $incoming,
        ?string $incomingDeviceId,
        ?CarbonInterface $existing,
        ?string $existingDeviceId,
    ): bool {
        if ($incoming === null) {
            return false;
        }

        if ($existing === null) {
            return true;
        }

        if ($incoming->greaterThan($existing)) {
            return true;
        }

        if ($incoming->equalTo($existing)) {
            return strcmp(
                (string) $incomingDeviceId,
                (string) $existingDeviceId,
            ) > 0;
        }

        return false;
    }
}
