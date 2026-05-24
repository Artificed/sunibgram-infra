#!/usr/bin/env bash

set -euo pipefail

DOMAIN="${DOMAIN:-sunibgram.com}"
LE_EMAIL="${LE_EMAIL:?LE_EMAIL env var required for LE registration}"
COMPOSE_DIR="/opt/sunibgram-infra/deploy/compose"

cd "${COMPOSE_DIR}"

echo "==> Generating temporary self-signed cert so nginx can start"
sudo docker run --rm \
  -v sunibgram_certbot_certs:/etc/letsencrypt \
  alpine:3 sh -c "
    apk add --no-cache openssl >/dev/null && \
    mkdir -p /etc/letsencrypt/live/${DOMAIN} && \
    openssl req -x509 -nodes -newkey rsa:2048 -days 1 \
      -keyout /etc/letsencrypt/live/${DOMAIN}/privkey.pem \
      -out /etc/letsencrypt/live/${DOMAIN}/fullchain.pem \
      -subj '/CN=localhost'
  "

echo "==> Starting nginx with temporary cert"
sudo docker compose up -d --no-deps nginx

echo "==> Removing temporary cert directory inside the volume"
sudo docker run --rm \
  -v sunibgram_certbot_certs:/etc/letsencrypt \
  alpine:3 rm -rf "/etc/letsencrypt/live/${DOMAIN}" \
                   "/etc/letsencrypt/archive/${DOMAIN}" \
                   "/etc/letsencrypt/renewal/${DOMAIN}.conf"

echo "==> Requesting real cert from Let's Encrypt"
sudo docker compose run --rm --entrypoint certbot certbot \
  certonly --webroot -w /var/www/certbot \
  --email "${LE_EMAIL}" \
  --agree-tos --no-eff-email \
  -d "${DOMAIN}"

echo "==> Reloading nginx with real cert"
sudo docker compose exec nginx nginx -s reload

echo "==> TLS setup complete. Renewal runs every 12h via the certbot container."
