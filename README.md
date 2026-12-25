# 💎 Amethyst Reminder

Private, local-first reminders for Android and Linux, built with Flutter and
[Prism UI](https://github.com/chen08209/prism_ui). Optional self-hosted Go server
for trusted devices. No required account, cloud service, advertising or analytics.

**Early development / v0.1.0** — please test on your own devices before relying
on it for important reminders.

## Features
- Adaptive dashboard with a weekly calendar, animated completion progress, upcoming reminder and grouped schedule.
- One-time, daily and weekly repeats; light/dark/system themes, configurable local accent color and reduced-motion support.
- Local and shared groups with independent colors and Lucide icons.
- Search and glass group filters, editing, notes and completion marks with a device name. Manage devices in Settings → Devices.
- Optional HTTPS sync with a durable outbox and per-device authentication.
- Rename or revoke trusted devices and send reminders to another device's inbox.
- Local Android notifications, Android background mailbox polling, Linux desktop notifications while running.
- Light/dark/system appearance.

## Run the client
Install Flutter 3.47+ and the Android SDK or Linux toolchain
(`clang cmake ninja-build pkg-config libgtk-3-dev libsecret-1-dev libjsoncpp-dev`
on Debian/Ubuntu). On Arch, install the equivalent packages. Linux pairing requires a running Secret Service provider (e.g. GNOME Keyring) to securely store its device token.

```sh
bash scripts/bootstrap-client.sh
cd client
flutter run -d linux
# Or connect an Android device and run flutter run -d <device-id>.
```

The bootstrap script regenerates ignored Gradle wrapper files and applies a small project-local import compatibility patch to Prism UI 0.2.0. Run it before Flutter builds. Builds are configured in GitHub Actions;
download the debug APK, Linux tar.gz and server executable directly from a successful Actions run without an outer ZIP. After downloading the server binary, run `chmod +x amethyst-server` before starting it.

## Run your own sync server
See [VPS setup](docs/deployment.md). Docker Compose includes a Go server and Caddy
for HTTPS. All devices paired to that server share one trusted workspace.

Local groups stay local even when sync is enabled. Shared groups are created
explicitly after pairing. Sync can be paused; local changes are kept and replayed
when it resumes. Group storage type is fixed at creation to prevent accidental
upload of private content. Explicitly copy a group to shared or local storage when needed.

## Project structure

```
client/    Flutter application (Android, Linux)
server/    Go HTTP API and persistent shared workspace
docs/      Deployment and synchronization design
scripts/   Build/scaffolding helpers
.github/   Tests, builds and issue templates
```

The interface uses Prism UI’s Liquid Glass, NavigationDock and NavigationSidebar. The glyph library and grouped inline form design in `client/lib/ui/app_glyphs.dart` are adapted from [FlClash contributors](https://github.com/concord-net/FlClash/blob/3bd22c49e67c1ae805a6278d102bd317435ad844/lib/ui/icons/app_glyphs.dart), GPL-3.0. The [Add Rule form](https://github.com/concord-net/FlClash/blob/3bd22c49e67c1ae805a6278d102bd317435ad844/lib/features/form/rule.dart) informs the reminder editor. Prism handles sheets, focusable inline controls and anchored popup menus. Lucide remains available for reminder-specific symbols. No proxy code is included.

On Linux, the custom GTK caption supports dragging and window controls. Pinning depends on compositor support. For audible alerts, install one of `pw-play`, `paplay` or `aplay`. The app plays its own short bell through the audio output, which can sound even when the desktop notification service is silenced. Disable it in Settings → Sound. Without a player the app requests the desktop notification theme sound. Android uses the existing system notification channel, so check that channel’s sound and system volume. Use Settings → Test notification to check delivery.

Read [protocol v1](docs/protocol.md), [security](SECURITY.md) and
[contributing](CONTRIBUTING.md).

## Known limits
- No instant push gateway: Android background mailbox polling is best-effort,
  and shared schedules refresh while the app runs. Linux must remain running.
- Android scheduled reminders are refreshed when the app opens; up to 30 days
  or 400 pending occurrences. Notification permissions and OS restrictions matter.
- Concurrent edits to one shared record use last-server-arrival resolution.
- The server is single-workspace, trusted and not E2E encrypted. Local content is
  plaintext in app-private storage. There is no automatic backup yet.
- Not a medical device or an emergency alerting tool.

## License
GPL-3.0-only, compatible with Prism UI. See LICENSE. Lucide icons and other
dependencies retain their respective licenses.
