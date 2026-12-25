# Contributing

1. Fork the repository, create a focused feature branch and open a PR against main.
2. Install Flutter 3.47+ with Android/Linux tooling and Go 1.24+.
3. Run `bash scripts/bootstrap-client.sh` from the root; see README for first run; test offline mode, pairing with two devices and notification permissions for relevant changes.
4. Format Dart and Go; run `flutter analyze`, `flutter test`, and `go test -race ./...`.
5. Include screenshots for UI changes, tests for behavior, and document migrations or protocol changes.

Use conventional commit-style messages when practical. Disclose substantial AI assistance honestly via commit trailers and/or the PR. By submitting contributions you agree to license them under GPL-3.0-only.

Do not upload actual medication schedules, tokens, VPS credentials, or personal device names in issues or screenshots.
