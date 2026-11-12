<?php

namespace App\Enums;

enum StockMovementType: string
{
    case Out = 'out';
    case Returned = 'returned';
    case Sale = 'sale';
    case Adjustment = 'adjustment';
}
