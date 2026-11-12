<?php

namespace App\Support;

use Carbon\CarbonImmutable;
use Carbon\CarbonInterface;

final class DateCodec
{
    public static function date(CarbonInterface|string|null $value): ?string
    {
        if ($value === null) {
            return null;
        }

        $date = $value instanceof CarbonInterface
            ? $value
            : CarbonImmutable::parse($value);

        return $date->format('Y-m-d');
    }

    public static function timestamp(CarbonInterface|string|null $value): ?string
    {
        if ($value === null) {
            return null;
        }

        $date = $value instanceof CarbonInterface
            ? $value
            : CarbonImmutable::parse($value);

        return $date->utc()->toIso8601String();
    }

    public static function parseDate(CarbonInterface|string|null $value): ?CarbonImmutable
    {
        if ($value === null || $value === '') {
            return null;
        }

        return $value instanceof CarbonInterface
            ? CarbonImmutable::instance($value)->startOfDay()
            : CarbonImmutable::parse($value)->startOfDay();
    }

    public static function parseTimestamp(CarbonInterface|string|null $value): ?CarbonImmutable
    {
        if ($value === null || $value === '') {
            return null;
        }

        return $value instanceof CarbonInterface
            ? CarbonImmutable::instance($value)->utc()
            : CarbonImmutable::parse($value)->utc();
    }
}
