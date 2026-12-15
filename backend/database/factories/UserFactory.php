<?php

namespace Database\Factories;

use App\Enums\UserRole;
use App\Models\User;
use App\Support\CodeHasher;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<User>
 */
class UserFactory extends Factory
{
    /**
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        return $this->credentialsFor(
            (string) fake()->numberBetween(100000, 999999),
            UserRole::Employee,
        );
    }

    public function owner(): static
    {
        return $this->state(fn (): array => ['role' => UserRole::Owner]);
    }

    public function employee(): static
    {
        return $this->state(fn (): array => ['role' => UserRole::Employee]);
    }

    public function withCode(string $code): static
    {
        return $this->state(function (array $attributes) use ($code): array {
            $credentials = CodeHasher::credentials($code);

            return [
                'code_hash' => $credentials['code_hash'],
                'offline_salt' => $credentials['offline_salt'],
                'offline_hash' => $credentials['offline_hash'],
            ];
        });
    }

    /**
     * @return array<string, mixed>
     */
    private function credentialsFor(string $code, UserRole $role): array
    {
        $credentials = CodeHasher::credentials($code);

        return [
            'name' => fake()->name(),
            'role' => $role,
            'code_hash' => $credentials['code_hash'],
            'offline_salt' => $credentials['offline_salt'],
            'offline_hash' => $credentials['offline_hash'],
            'code_version' => 1,
            'must_change_code' => false,
            'is_active' => true,
        ];
    }
}
