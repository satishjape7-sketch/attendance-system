#!/usr/bin/env bash
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
cd /home/ubuntu/attendance-backend
sudo apt-get update -qq
sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends docker.io docker-compose-v2 nginx openssl ca-certificates curl
sudo systemctl enable --now docker nginx
if [ ! -f .env ]; then
  umask 077
  printf 'POSTGRES_PASSWORD=%s\nJWT_SECRET=%s\nCORS_ORIGINS=http://localhost:8080,http://127.0.0.1:8080\n' \
    "$(openssl rand -hex 32)" "$(openssl rand -hex 32)" > .env
fi
chmod 600 .env
sudo docker compose build api
sudo docker compose up -d
for attempt in $(seq 1 60); do
  if curl -fsS http://127.0.0.1:3000/health/ready; then break; fi
  if [ "$attempt" -eq 60 ]; then sudo docker compose logs --tail=80 api migrate; exit 1; fi
  sleep 2
done
sudo install -d -m 755 /var/www/letsencrypt /var/www/letsencrypt/.well-known /var/www/letsencrypt/.well-known/acme-challenge
sudo install -m 644 deploy/nginx-http.conf /etc/nginx/sites-available/attendance-backend
sudo ln -sfn /etc/nginx/sites-available/attendance-backend /etc/nginx/sites-enabled/attendance-backend
sudo nginx -t
sudo systemctl reload nginx
if command -v ufw >/dev/null && sudo ufw status | grep -q '^Status: active'; then
  sudo ufw allow 'Nginx Full'
fi
sudo docker compose ps
sudo docker compose version
curl -fsS -H 'Host: 15.134.232.106' http://127.0.0.1/health/ready
