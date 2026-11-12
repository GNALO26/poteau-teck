<?php

namespace App\Enums;

enum ClientType: string
{
    case Individual = 'individual';
    case Company = 'company';

    public function label(): string
    {
        return $this === self::Individual ? 'Particulier' : 'Entreprise';
    }
}
