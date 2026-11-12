<?php

namespace App\Enums;

enum PriceMode: string
{
    case Day = 'day';
    case Unit = 'unit';
    case Fixed = 'fixed';

    public function amount(int $quantity, int $unitPrice, int $days): int
    {
        return match ($this) {
            self::Day => $quantity * $unitPrice * $days,
            self::Unit => $quantity * $unitPrice,
            self::Fixed => $unitPrice,
        };
    }
}
