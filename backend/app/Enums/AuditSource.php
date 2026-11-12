<?php

namespace App\Enums;

enum AuditSource: string
{
    case Client = 'client';
    case Server = 'server';
}
