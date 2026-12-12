#!/usr/bin/env bash
# Restore a system app removed for user 0 by debloat.sh. Usage: ./restore.sh <adb serial> <package> [...]
# Android 5.0 has no `pm install-existing`; reinstalling the /system APK re-enables it for user 0.
# Expect it to take up to ~2 min and print INSTALL_FAILED_DEXOPT — check the final line instead.
SERIAL="${1:-}"; shift || true
[ -n "$SERIAL" ] && [ $# -gt 0 ] || { echo "usage: $0 <adb serial> <package> [...]"; exit 1; }
adb() { command adb -s "$SERIAL" "$@"; }   # every adb call names the phone
for p in "$@"; do
  path=$(adb shell pm list packages -u -f "$p" | tr -d '\r' | grep "=$p\$" | sed 's/^package://; s/=.*//')
  [ -z "$path" ] && { echo "$p: not on device (was a /data app? reinstall from an APK)"; continue; }
  adb shell pm install -r "$path"
  adb shell dumpsys package "$p" | grep -m1 'User 0:' | tr -d '\r'
done
