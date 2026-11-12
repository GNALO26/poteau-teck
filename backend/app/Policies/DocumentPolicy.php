<?php

namespace App\Policies;

use App\Models\Document;
use App\Models\User;

class DocumentPolicy
{
    public function viewAny(User $user): bool
    {
        return true;
    }

    public function view(User $user, Document $document): bool
    {
        return true;
    }

    public function audit(User $user, Document $document): bool
    {
        return $user->isOwner();
    }

    public function verifyStock(User $user, Document $document): bool
    {
        return $user->isOwner();
    }

    public function uploadPdf(User $user, Document $document): bool
    {
        return true;
    }
}
