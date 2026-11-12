<?php

namespace Tests\Unit;

use App\Services\Sync\LwwResolver;
use Carbon\CarbonImmutable;
use Tests\TestCase;

class LwwResolverTest extends TestCase
{
    public function test_newer_timestamp_wins(): void
    {
        $resolver = new LwwResolver();
        $now = CarbonImmutable::parse('2026-01-01T10:00:00Z');

        $this->assertTrue($resolver->incomingWins(
            $now->addSecond(),
            'device-a',
            $now,
            'device-z',
        ));

        $this->assertFalse($resolver->incomingWins(
            $now->subSecond(),
            'device-z',
            $now,
            'device-a',
        ));
    }

    public function test_equal_timestamps_are_broken_by_device_id(): void
    {
        $resolver = new LwwResolver();
        $now = CarbonImmutable::parse('2026-01-01T10:00:00Z');

        $this->assertTrue($resolver->incomingWins($now, 'device-b', $now, 'device-a'));
        $this->assertFalse($resolver->incomingWins($now, 'device-a', $now, 'device-b'));
        $this->assertFalse($resolver->incomingWins($now, 'device-a', $now, 'device-a'));
    }

    public function test_future_clock_is_clamped(): void
    {
        $resolver = new LwwResolver();
        $raw = CarbonImmutable::now()->addDays(3)->toIso8601String();

        [$date, $skewed] = $resolver->parseIncoming($raw);

        $this->assertTrue($skewed);
        $this->assertNotNull($date);
        $this->assertTrue($date->lessThanOrEqualTo(CarbonImmutable::now()->addHours(24)));
    }
}
