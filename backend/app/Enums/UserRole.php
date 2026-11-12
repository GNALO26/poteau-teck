<?php

namespace App\Enums;

enum UserRole: string
{
    case Owner = 'owner';
    case Employee = 'employee';

    public function label(): string
    {
        return $this === self::Owner ? 'Propriétaire' : 'Employé';
    }

    public function isOwner(): bool
    {
        return $this === self::Owner;
    }
}
