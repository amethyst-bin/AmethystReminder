# Amethyst Reminder — contributor/agent guide

Amethyst Reminder is an open-source, local-first reminder app for Android and Linux. It is not a medical decision tool.

## Repository layout
- `client/`: Flutter, Dart, Prism UI; local persistence, schedule engine, notifications, sync.
- `server/`: Go standard-library HTTP server; persistent shared workspace, device auth and mailbox.
- `docs/`: protocol and deployment contract.
- `.github/workflows/`: verification and build jobs.

## Development
- Flutter 3.47+ and Go 1.24+. Run `bash scripts/bootstrap-client.sh` from the root (Prism UI compatibility patch), then `flutter analyze` and `flutter test` in client; `go test -race ./...` in server.
- Run `dart format lib test` and `gofmt` on changed Go files.
- Keep dependencies small and verify their licenses (GPL-3.0-compatible).
- Use Prism UI components for primary UI; use platform-native/Material pickers where Prism lacks a needed control. Use Lucide for app-specific icons.
- Preserve offline behavior: local groups are never included in the sync outbox. Changes and outbox must be persisted together; never clear unsent operations on network failure.
- Preserve occurrence IDs across devices/time zones. Store UTC instant and IANA creation zone.
- Never put real domains, enrollment secrets, device tokens, logs containing private reminder contents, or personal data into commits/tests. Use synthetic fixtures.
- Do not claim guaranteed background delivery. Android local alarms, background inbox polling and Linux session behavior differ.
- Changes to protocol must include tests and update docs. Keep API version backward compatible.
- Use feature branches and focused commits. Include a truthful AI co-author trailer where AI authored changes: `Co-authored-by: Codex <codex@openai.com>`. Do not claim affiliation or human authorship.
