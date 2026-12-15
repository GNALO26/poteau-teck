<?php

namespace App\Providers;

use App\Models\Client;
use App\Models\Document;
use App\Models\Material;
use App\Models\Note;
use App\Models\PersonalAccessToken;
use App\Models\User;
use App\Policies\ClientPolicy;
use App\Policies\DocumentPolicy;
use App\Policies\MaterialPolicy;
use App\Policies\NotePolicy;
use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;
use Laravel\Sanctum\Sanctum;

class AppServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        //
    }

    public function boot(): void
    {
        Sanctum::usePersonalAccessTokenModel(PersonalAccessToken::class);

        RateLimiter::for('api', function (Request $request): Limit {
            return Limit::perMinute(120)->by(
                $request->user()?->id ?? $request->ip()
            );
        });

        RateLimiter::for('login', function (Request $request): array {
            $deviceId = (string) $request->input('device.id', 'unknown');

            return [
                Limit::perMinute(10)->by('login-device:'.$request->ip().':'.$deviceId),
                Limit::perMinute(30)->by('login-ip:'.$request->ip()),
            ];
        });

        RateLimiter::for('sync', function (Request $request): Limit {
            return Limit::perMinute(60)->by(
                'sync:'.($request->user()?->id ?? $request->ip())
            );
        });

        Gate::policy(Document::class, DocumentPolicy::class);
        Gate::policy(Material::class, MaterialPolicy::class);
        Gate::policy(Client::class, ClientPolicy::class);
        Gate::policy(Note::class, NotePolicy::class);

        Gate::define('view-bilans', fn (User $user): bool => $user->isOwner());
        Gate::define('manage-conflicts', fn (User $user): bool => $user->isOwner());
        Gate::define('manage-devices', fn (User $user): bool => $user->isOwner());
        Gate::define('view-number-ranges', fn (User $user): bool => $user->isOwner());
    }
}
