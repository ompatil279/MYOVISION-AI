#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed lib test scripts
flutter analyze --no-pub
flutter test --no-pub
case "${1:-android}" in
 android) flutter build apk --debug --no-pub ;;
 simulator) flutter build ios --simulator --debug --no-pub ;;
 device) flutter build ios --release --no-codesign --no-pub ;;
 tests) ;;
 *) echo "Choose android, simulator, device or tests" >&2; exit 2 ;;
esac
