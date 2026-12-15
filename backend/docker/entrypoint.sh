#!/bin/sh
set -e

# Render injecte PORT (10000 par défaut) ; en local/Docker Compose on reste sur 80.
PORT="${PORT:-80}"
if [ -d /etc/apache2 ]; then
    sed -ri "s/^Listen [0-9]+$/Listen ${PORT}/" /etc/apache2/ports.conf
    sed -ri "s/:80>/:${PORT}>/g" /etc/apache2/sites-available/*.conf
fi

chown -R www-data:www-data storage bootstrap/cache 2>/dev/null || true

# Initialisation idempotente MongoDB (index + seed) à chaque démarrage.
# Désactivable avec RUN_SETUP=false. Fonctionne même sans Pre-Deploy Command.
RUN_SETUP_NORMALIZED="$(printf '%s' "${RUN_SETUP:-true}" | tr '[:upper:]' '[:lower:]')"
case "$RUN_SETUP_NORMALIZED" in
    false|0|no)
        echo "==> poteau:setup ignoré (RUN_SETUP=${RUN_SETUP})."
        ;;
    *)
        echo "==> Initialisation MongoDB (php artisan poteau:setup)..."
        php artisan poteau:setup --no-interaction
        ;;
esac

php artisan config:cache
php artisan route:cache
php artisan view:cache

exec "$@"
