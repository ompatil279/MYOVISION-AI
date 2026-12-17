#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
flutter pub get --enforce-lockfile
exec flutter run --no-pub "$@"
