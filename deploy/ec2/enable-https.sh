#!/usr/bin/env bash
set -euo pipefail
cd /home/ubuntu/attendance-backend
sudo docker run --rm \
  -v /etc/letsencrypt:/etc/letsencrypt \
  -v /var/lib/letsencrypt:/var/lib/letsencrypt \
  -v /var/log/letsencrypt:/var/log/letsencrypt \
  -v /var/www/letsencrypt:/var/www/letsencrypt \
  certbot/certbot:v5.4.0 certonly --non-interactive --agree-tos \
  --register-unsafely-without-email --preferred-profile shortlived \
  --webroot --webroot-path /var/www/letsencrypt --ip-address 15.134.232.106 \
  --cert-name 15.134.232.106 --keep-until-expiring
sudo install -m 644 deploy/nginx-https.conf /etc/nginx/sites-available/attendance-backend
sudo nginx -t
sudo systemctl reload nginx
sudo install -m 755 deploy/renew-tls.sh /usr/local/sbin/attendance-renew-tls
sudo install -m 644 deploy/attendance-renew-tls.service /etc/systemd/system/attendance-renew-tls.service
sudo install -m 644 deploy/attendance-renew-tls.timer /etc/systemd/system/attendance-renew-tls.timer
sudo systemctl daemon-reload
sudo systemctl disable --now certbot.timer 2>/dev/null || true
sudo systemctl enable --now attendance-renew-tls.timer
curl -fsS --resolve 15.134.232.106:443:127.0.0.1 https://15.134.232.106/health/ready
