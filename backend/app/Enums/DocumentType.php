<?php

namespace App\Enums;

enum DocumentType: string
{
    case Invoice = 'invoice';
    case Quote = 'quote';

    public function prefix(): string
    {
        return $this === self::Invoice ? 'FAC' : 'DEV';
    }

    public function label(): string
    {
        return $this === self::Invoice ? 'Facture' : 'Devis';
    }

    public function isInvoice(): bool
    {
        return $this === self::Invoice;
    }

    public function isQuote(): bool
    {
        return $this === self::Quote;
    }

    public static function fromPrefix(string $prefix): ?self
    {
        return match (strtoupper($prefix)) {
            'FAC' => self::Invoice,
            'DEV' => self::Quote,
            default => null,
        };
    }
}
