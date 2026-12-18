#!/usr/bin/env bash
# Read-only sampling. No resets, captures, screen changes or uploads.
set -eu
pkg=ai.myovision.myovision
duration=${1:-600}
[[ $duration =~ ^[1-9][0-9]*$ ]] || exit 2
adb get-state | grep -qx device
adb shell pidof "$pkg" >/dev/null || { echo 'Open MYOVISION first' >&2; exit 1; }
umask 077
out=$(mktemp -d "${TMPDIR:-/tmp}/myovision.XXXXXXXX")
echo "Saving diagnostics locally in $out"
start=$SECONDS
while :; do
  elapsed=$((SECONDS-start))
  {
    date -u
    adb shell dumpsys battery
    adb shell dumpsys meminfo "$pkg"
    adb shell dumpsys gfxinfo "$pkg"
    adb shell dumpsys batterystats "$pkg"
  } > "$out/$elapsed.txt"
  remaining=$((duration+start-SECONDS))
  if (( remaining <= 0 )); then break; fi
  sleep "$((remaining < 60 ? remaining : 60))"
done
