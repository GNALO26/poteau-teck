#!/bin/sh
set -e

chown -R www-data:www-data storage bootstrap/cache 2>/dev/null || true

if [ "${RUN_SETUP:-false}" = "true" ]; then
    php artisan poteau:setup --no-interaction
fi

php artisan config:cache
php artisan route:cache
php artisan view:cache

exec "$@"
