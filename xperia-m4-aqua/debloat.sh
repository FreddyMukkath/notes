#!/usr/bin/env bash
# Xperia M4 Aqua (E2303, Android 5.0, 26.1.A.3.111) debloat — 2026-11-28
# Android 5.0 shell can't `pm disable-user`, so system apps are removed for user 0 only
# (`pm uninstall -k --user 0`). APKs stay in /system. Restore one with:
#   ./restore.sh <serial> <package>   (reinstalls from its /system path; may take ~2 min, ignore DEXOPT error)
# Usage: ./debloat.sh <adb serial>
# Preinstalled /data apps (2015 versions) are fully uninstalled.
set -u
SERIAL="${1:-}"; [ -n "$SERIAL" ] || { echo "usage: $0 <adb serial>"; exit 1; }
adb() { command adb -s "$SERIAL" "$@"; }   # every adb call names the phone
cd "$(dirname "$0")"
LOG=debloat.log
echo "=== run $(date -Is)" >> "$LOG"

# Preinstalled third-party (in /data) — full uninstall. Small Browser kept (small app).
USER_APPS=(
  com.amazon.kindle com.dropbox.android com.ebay.mobile com.facebook.katana com.s.antivirus
  com.scee.psxandroid com.sonyericsson.trackid com.sonymobile.androidapp.diagnostics
  com.sonymobile.partyshare com.sony.nfx.app.sfrc com.vodafone.android.myweb.launcher
  com.vodafone.smhs uk.amazon.mShop.android
)

# System apps — removed for user 0 only (reversible).
SYSTEM_APPS=(
  # carrier / telemetry / dead services
  com.vodafone.vodafone360updates com.ebay.carrier com.sonymobile.anondata com.sonyericsson.idd.agent
  com.realvnc.android.remote com.sonymobile.xperialounge.services com.sonymobile.entrance
  com.sony.snei.np.android.account com.sony.snei.vu com.sonymobile.playanywhere com.sonymobile.podcast
  com.sonymobile.moviecreator com.sonymobile.moviecreator.rmm com.sonymobile.retaildemo
  com.sonyericsson.socialengine.plugins.facebook com.sonyericsson.facebook.proxylogin
  com.sonyericsson.androidapp.fbcalendarsync com.sonyericsson.androidapp.fbmusiclike com.sonymobile.twitter.account
  # Google extras
  com.google.android.music com.google.android.videos com.google.android.talk com.google.android.street
  com.google.android.apps.docs com.google.android.googlequicksearchbox
  # cosmetic / extras (live wallpapers and small apps kept)
  com.sonymobile.androidapp.cameraaddon.areffect com.sonymobile.androidapp.cameraaddon.arfun
  com.sonymobile.china.photoeditor com.mobisystems.office com.sonymobile.sketch
  com.sonymobile.music.youtubeplugin com.sonymobile.music.wikipediaplugin
  com.sonymobile.music.googlelyricsplugin com.sonymobile.music.youtubekaraokeplugin com.sonymobile.helpapp7
)

run() { # $1=mode $2=pkg
  local path; path=$(adb shell pm list packages -u -f "$2" | tr -d '\r' | grep "=$2\$" | sed 's/^package://; s/=.*//')
  if [ -z "$path" ]; then echo "SKIP  $2 (not present)" | tee -a "$LOG"; return; fi
  if [ "$1" = user ]; then r=$(adb shell pm uninstall "$2" | tr -d '\r')
  else r=$(adb shell pm uninstall -k --user 0 "$2" | tr -d '\r'); fi
  echo "$r  $1  $2  $path" | tee -a "$LOG"
}

for p in "${USER_APPS[@]}"; do run user "$p"; done
for p in "${SYSTEM_APPS[@]}"; do run system "$p"; done
echo "/data: $(adb shell df /data | tail -1)" | tee -a "$LOG"
