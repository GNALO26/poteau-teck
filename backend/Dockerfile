FROM composer:2 AS vendor

WORKDIR /app

COPY composer.json composer.lock ./

# L'extension mongodb n'est pas présente dans l'image Composer ; elle est
# compilée dans l'image d'exécution ci-dessous. On ignore donc uniquement
# cette exigence de plateforme pendant l'installation des dépendances.
RUN composer install \
    --no-dev \
    --no-autoloader \
    --no-scripts \
    --prefer-dist \
    --no-interaction \
    --ignore-platform-req=ext-mongodb

COPY . .

RUN composer dump-autoload --optimize --no-scripts --ignore-platform-req=ext-mongodb

FROM php:8.4-apache

ENV APACHE_DOCUMENT_ROOT=/var/www/html/public

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        $PHPIZE_DEPS \
        libonig-dev \
        libicu-dev \
        libzip-dev \
        libssl-dev \
        unzip \
    && pecl install mongodb-2.5.10 \
    && docker-php-ext-enable mongodb \
    && docker-php-ext-install intl zip mbstring opcache \
    && a2enmod rewrite headers \
    && rm -rf /var/lib/apt/lists/*

RUN sed -ri -e 's!/var/www/html!${APACHE_DOCUMENT_ROOT}!g' /etc/apache2/sites-available/*.conf \
    && sed -ri -e 's!/var/www/!${APACHE_DOCUMENT_ROOT}!g' /etc/apache2/apache2.conf /etc/apache2/conf-available/*.conf

WORKDIR /var/www/html

COPY --from=vendor /app /var/www/html

RUN mkdir -p storage/framework/cache storage/framework/sessions storage/framework/views bootstrap/cache \
    && chown -R www-data:www-data storage bootstrap/cache

COPY docker/entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

EXPOSE 80

ENTRYPOINT ["entrypoint.sh"]
CMD ["apache2-foreground"]
