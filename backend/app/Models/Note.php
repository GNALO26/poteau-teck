<?php

namespace App\Models;

use App\Enums\UserRole;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;

#[Fillable([
    'id',
    'city_id',
    'text',
    'author_name',
    'author_role',
    'user_id',
    'note_created_at',
    'client_updated_at',
    'origin_device_id',
    'server_revision',
    'deleted_at',
])]
class Note extends Model
{
    use HasUuids;

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'author_role' => UserRole::class,
            'note_created_at' => 'datetime',
            'client_updated_at' => 'datetime',
            'server_revision' => 'integer',
            'deleted_at' => 'datetime',
        ];
    }

    public function isDeleted(): bool
    {
        return $this->deleted_at !== null;
    }
}
