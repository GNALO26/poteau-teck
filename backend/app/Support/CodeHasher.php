<?php

namespace App\Support;

use Illuminate\Support\Facades\Hash;

final class CodeHasher
{
    /**
     * @return array{code_hash: string, offline_salt: string, offline_hash: string}
     */
    public static function credentials(string $code): array
    {
        $salt = self::newSalt();

        return [
            'code_hash' => Hash::make($code),
            'offline_salt' => $salt,
            'offline_hash' => self::offlineHash($salt, $code),
        ];
    }

    public static function verifyOnline(string $code, string $hash): bool
    {
        return Hash::check($code, $hash);
    }

    public static function verifyOffline(string $code, string $salt, string $hash): bool
    {
        return hash_equals($hash, self::offlineHash($salt, $code));
    }

    public static function offlineHash(string $salt, string $code): string
    {
        return hash('sha256', $salt.':'.$code);
    }

    public static function newSalt(): string
    {
        return rtrim(strtr(base64_encode(random_bytes(16)), '+/', '-_'), '=');
    }
}
