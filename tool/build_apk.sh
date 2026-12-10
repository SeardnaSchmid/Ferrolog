#!/usr/bin/env bash
# Builds the release APK with the version from pubspec.yaml and the commit
# count as build number, so every build of a newer commit (PR branches too)
# installs over the old one. With --install it puts it on the connected phone
# via `adb install -r`, which keeps the app data (never `flutter install`).
set -euo pipefail
cd "$(dirname "$0")/.."

name=$(sed -nE 's/^version: *([0-9]+\.[0-9]+\.[0-9]+).*/\1/p' pubspec.yaml)
build=$(git rev-list --count HEAD)
echo "Building $name+$build ($(git rev-parse --abbrev-ref HEAD))"
flutter build apk --release --build-name="$name" --build-number="$build"

if [ "${1:-}" = --install ]; then
  adb=~/Android/Sdk/platform-tools/adb
  device=$("$adb" devices | awk 'NR > 1 && $2 == "device" { print $1; exit }')
  if [ -z "$device" ]; then echo "No device connected" >&2; exit 1; fi
  "$adb" -s "$device" install -r build/app/outputs/flutter-apk/app-release.apk
fi
