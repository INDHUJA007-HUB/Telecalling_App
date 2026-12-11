#!/bin/sh
set -e

# --- Render supplies the public port in $PORT ---------------------------------
export PORT="${PORT:-10000}"

# Render nginx's server block so it listens on the public port.
envsubst '${PORT}' < /etc/nginx/templates/default.conf.template > /etc/nginx/conf.d/default.conf

cd /var/www/html

# Ensure writable dirs exist even if a volume/permissions changed at runtime.
mkdir -p storage/app/private storage/framework/cache storage/framework/sessions \
    storage/framework/views storage/logs bootstrap/cache
chown -R www-data:www-data storage bootstrap/cache 2>/dev/null || true

# --- Laravel bootstrap: cache config/routes and run migrations (idempotent) ----
php artisan package:discover --ansi || true
php artisan config:clear || true
php artisan config:cache
php artisan route:cache
php artisan event:cache || true

php artisan migrate --force || echo "WARN: migrate failed - check the DB_* environment variables"

# --- Hand off to supervisor (php-fpm + nginx + reverb + queue + scheduler) -----
exec supervisord -n -c /etc/supervisor/conf.d/myconnect.conf
