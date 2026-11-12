<?php

namespace App\Enums;

enum RevisionChangeKind: string
{
    case Upsert = 'upsert';
    case Delete = 'delete';
    case Append = 'append';
}
