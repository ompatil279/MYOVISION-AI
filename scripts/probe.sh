#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'if [ -n "${pid:-}" ]; then kill "$pid" 2>/dev/null || true; fi; rm -rf "$work"' EXIT
export MYOVISION_DATA="$work" PROBE_CERT="$work/local.pem"
export MYOVISION_SYNC_TOKEN="$(openssl rand -hex 32)"
openssl req -new -x509 -newkey rsa:2048 -nodes -days 1 -subj /CN=localhost -addext subjectAltName=IP:127.0.0.1 -keyout "$work/key" -out "$PROBE_CERT" 2>/dev/null
python -m uvicorn service.main:app --host 127.0.0.1 --port 18769 --ssl-keyfile "$work/key" --ssl-certfile "$PROBE_CERT" &
pid=$!
curl --retry 6 --retry-connrefused --retry-delay 1 --cacert "$PROBE_CERT" -fsS https://127.0.0.1:18769/health
kill -0 "$pid"
flutter test --no-pub scripts/sync_probe.dart -r expanded
