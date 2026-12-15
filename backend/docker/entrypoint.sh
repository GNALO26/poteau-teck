#!/bin/sh
set -e

# Render injecte PORT (10000 par défaut) ; en local/Docker Compose on reste sur 80.
PORT="${PORT:-80}"
if [ -d /etc/apache2 ]; then
    sed -ri "s/^Listen [0-9]+$/Listen ${PORT}/" /etc/apache2/ports.conf
    sed -ri "s/:80>/:${PORT}>/g" /etc/apache2/sites-available/*.conf
fi

chown -R www-data:www-data storage bootstrap/cache 2>/dev/null || true

if [ "${RUN_SETUP:-false}" = "true" ]; then
    php artisan poteau:setup --no-interaction
fi

php artisan config:cache
php artisan route:cache
php artisan view:cache

exec "$@"
