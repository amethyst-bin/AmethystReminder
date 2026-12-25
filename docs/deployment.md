# Self-hosting on a VPS

Requirements: a Linux VPS, Docker Engine + Compose, a domain pointing to the VPS.
Open TCP 80/443 (UDP 443 optional for HTTP/3); do not expose the Go HTTP port.
Caddy obtains TLS certificates automatically once DNS and firewall are correct.

```sh
git clone https://github.com/amethyst-bin/AmethystReminder.git
cd AmethystReminder
cp .env.example .env
openssl rand -hex 32
# Edit .env: set AMETHYST_DOMAIN and paste the secret you generated.
chmod 600 .env
docker compose up -d --build
docker compose ps
curl https://reminders.example.com/health
```

Open Devices → Connect server in the app. Enter the HTTPS origin, shared
enrollment secret and a friendly device name, then repeat on a trusted second
device. Do not send the secret through public channels. Rotate it after setup
if desired; existing per-device tokens keep working.

Use a separate private deployment for a different family. No public registration
or hosted Amethyst server is needed. Remember that server operators can access
all shared content.

## Backup and update
Stop the server briefly before exporting the reminders volume, or copy its
atomically replaced state.json to an encrypted backup. Keep the enrollment secret and
backup separately secured. Rebuild with `git pull && docker compose up -d --build`.
Never run `docker compose down -v` unless you intend to delete your data.

## Notifications
Android schedules local notifications up to a 30-day horizon (maximum 400),
refreshed when the app is opened. Exact alarms require the user to grant them.
A server enrollment secret can also be used from the Devices menu to revoke a lost device.
Android WorkManager polls the remote mailbox roughly every 15 minutes or later;
delivery can be delayed by battery restrictions, network or force-stop. Local
alarms do not require a server. Background polling only handles addressed
messages; the shared schedule refreshes in the running client.
Linux needs a running app and a desktop notification service; keep it open or
start it at login. There is no system-wide public push service. Test reminders
on your actual device and maintain a separate backup for time-critical medication.
