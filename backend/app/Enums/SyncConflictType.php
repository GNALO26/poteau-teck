<?php

namespace App\Enums;

enum SyncConflictType: string
{
    case Stock = 'stock';
    case OverPayment = 'over_payment';
    case OverReturn = 'over_return';
    case LineWithReturns = 'line_with_returns';
    case NumberDuplicate = 'number_duplicate';
    case ClockSkew = 'clock_skew';
    case DocumentClosed = 'document_closed';
    case AppendMismatch = 'append_mismatch';
}
