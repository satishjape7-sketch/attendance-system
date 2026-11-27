# EC2 backend deployment

This configuration deploys the Node API and PostgreSQL. Flutter files are not part of the server package.

The instance is `ubuntu@ec2-15-134-232-106.ap-southeast-2.compute.amazonaws.com`. Its application directory is `/home/ubuntu/attendance-backend`.

1. Push the reviewed source commit to GitHub. Export only `backend/` and `deploy/ec2/` from that exact commit into the server directory, placing `compose.yaml` at its root and the other deployment files in `deploy/`.
2. Run `bash deploy/setup.sh`. This installs Docker/Nginx, generates server-only secrets, builds with the dependency lockfile, runs migrations and starts the API. PostgreSQL has no published port; API port 3000 binds to loopback.
3. Allow inbound TCP 80 and 443 in the EC2 security group. Run `bash deploy/enable-https.sh` to obtain an IP certificate, configure HTTPS and enable automatic renewal. The HTTPS API base URL is `https://15.134.232.106/api/v1` once issuance and external connectivity are verified.
4. Provision the administrator with `node src/database/provision-admin.js` inside the API container, supplying `ADMIN_EMAIL`, `ADMIN_NAME` and `ADMIN_PASSWORD` through a temporary protected environment file. An operator can explicitly set `ALLOW_SHORT_INITIAL_ADMIN_PASSWORD=true` for an initial password of 8–11 characters; this does not change normal password requirements. Remove the temporary file after use.

Keep `.env`, private keys and database volumes out of Git. Never use `docker compose down -v` when updating. Store the deployed source SHA in `SOURCE_COMMIT` to identify the running release.

Checks: `sudo docker compose ps`, `/health/ready`, authenticated admin login, and `sudo systemctl list-timers attendance-renew-tls.timer`. Certificate renewal can be tested with the same Certbot container and mounts using `renew --dry-run --no-random-sleep-on-renew`.
