FROM composer:2 AS pear
RUN mkdir -p /tmp/pear \
    && composer require --working-dir=/tmp/pear --no-interaction pear/pear:1.10.18 \
    && mkdir -p /usr/local/lib/php \
    && cp -a /tmp/pear/vendor/pear/pear/. /usr/local/lib/php/ \
    && cp -a /tmp/pear/vendor/pear/archive_tar/. /usr/local/lib/php/ \
    && cp -a /tmp/pear/vendor/pear/console_getopt/. /usr/local/lib/php/ \
    && cp -a /tmp/pear/vendor/pear/structures_graph/. /usr/local/lib/php/ \
    && cp -a /tmp/pear/vendor/pear/xml_util/. /usr/local/lib/php/ \
    && sed -i 's/@PEAR-VER@/1.10.18/g' /usr/local/lib/php/PEAR/Dependency2.php

FROM dunglas/frankenphp:1-php8.6-trixie AS app

COPY --from=pear /usr/local/lib/php/ /usr/local/lib/php/
COPY --from=pear /tmp/pear/vendor/pear/pear/scripts/pear.sh /usr/local/bin/pear
COPY --from=pear /tmp/pear/vendor/pear/pear/scripts/pecl.sh /usr/local/bin/pecl
ENV PHP_PEAR_INSTALL_DIR=/usr/local/lib/php

RUN cp "$PHP_INI_DIR/php.ini-production" "$PHP_INI_DIR/php.ini" \
    && chmod +x /usr/local/bin/pear /usr/local/bin/pecl \
    && install-php-extensions intl mbstring opcache pcntl pdo_mysql pdo_sqlite zip opentelemetry

WORKDIR /var/www/html

FROM app AS build

COPY --from=composer:2 /usr/bin/composer /usr/bin/composer
COPY . .
RUN mkdir -p storage/framework/cache/data storage/framework/sessions \
        storage/framework/views storage/logs bootstrap/cache \
    && test -f composer.lock \
    && composer install \
    --no-dev \
    --no-interaction \
    --prefer-dist \
    --no-progress \
    --no-scripts \
    --optimize-autoloader
RUN php artisan package:discover --ansi

FROM app AS devcontainer

ARG UID=1000
ARG GID=1000
RUN groupadd -g ${GID} devuser \
    && useradd -m -u ${UID} -g ${GID} -s /bin/bash devuser

COPY --from=composer:2 /usr/bin/composer /usr/bin/composer
RUN apt-get update \
    && apt-get install -y --no-install-recommends git openssh-client unzip \
    && rm -rf /var/lib/apt/lists/*
ENV APP_ENV=local \
    APP_DEBUG=true
USER devuser

FROM app AS runtime

ENV APP_ENV=production \
    APP_DEBUG=false \
    LOG_CHANNEL=stderr \
    OTEL_PHP_AUTOLOAD_ENABLED=true \
    XDG_CONFIG_HOME=/tmp/caddy/config \
    XDG_DATA_HOME=/tmp/caddy/data

WORKDIR /var/www/html
COPY --from=build --chown=www-data:www-data /var/www/html ./
RUN mkdir -p "$XDG_CONFIG_HOME" "$XDG_DATA_HOME" \
    && chown -R www-data:www-data "$XDG_CONFIG_HOME" "$XDG_DATA_HOME"
USER www-data
EXPOSE 8080
EXPOSE 9090
ENTRYPOINT ["bash", "docker/entrypoint.sh"]
