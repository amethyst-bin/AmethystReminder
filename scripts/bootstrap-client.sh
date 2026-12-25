#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../client"
if [[ ! -f android/gradlew || ! -f android/gradle/wrapper/gradle-wrapper.jar ]]; then
  temp="$(mktemp -d)"
  trap 'rm -rf "$temp"' EXIT
  flutter create --platforms=android --org com.amethystbin --project-name amethyst_reminder --no-pub "$temp/amethyst_reminder"
  cp "$temp/amethyst_reminder/android/gradlew" android/gradlew
  chmod +x android/gradlew
  cp "$temp/amethyst_reminder/android/gradlew.bat" android/gradlew.bat
  cp "$temp/amethyst_reminder/android/gradle/wrapper/gradle-wrapper.jar" android/gradle/wrapper/
fi
flutter pub get
python3 ../scripts/patch-prism.py
flutter pub get
