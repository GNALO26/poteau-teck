<?php

namespace App\Enums;

enum SyncOperationStatus: string
{
    case Applied = 'applied';
    case Duplicate = 'duplicate';
    case Conflict = 'conflict';
    case Rejected = 'rejected';
}
