#!/bin/bash
# Staged suspend test using the kernel's pm_test. Stages freezer/devices/platform
# never fully sleep: they go part-way, wait ~5 s, and come back by themselves.
# Stage 'sleep' is a REAL light sleep (s2idle) with a 40 s clock alarm to wake it.
# Stage 'deep' is a REAL deep sleep (S3), no alarm: wake it with a key or the power button.
# Usage: sudo bash suspend-test.sh freezer|devices|platform|sleep|deep [keep-tb-power|no-tb-driver]
# keep-tb-power: do not let the Thunderbolt/USB-C chip be fully powered off (D3cold)
# no-tb-driver: same, and also unload the thunderbolt driver for the test
# Settings used here are in RAM only; a reboot resets all of them.
set -u
stage="${1:-}"
case "$stage" in freezer|devices|platform|sleep|deep) ;; *) echo "Usage: sudo bash $0 freezer|devices|platform|sleep|deep"; exit 1;; esac
[ "$(id -u)" = 0 ] || { echo "Run with sudo."; exit 1; }

opt="${2:-}"
case "$opt" in ""|keep-tb-power|no-tb-driver) ;; *) echo "Unknown option: $opt"; exit 1;; esac
P=/sys/bus/pci/devices
# Alpine Ridge bridges + Thunderbolt (06) + USB-C controller with the OS disk (07)
tb="0000:00:01.1 0000:04:00.0 0000:05:00.0 0000:05:01.0 0000:05:02.0 0000:05:04.0 0000:06:00.0 0000:07:00.0"
declare -A old_d3
if [ -n "$opt" ]; then
  [ "$(cat $P/0000:07:00.0/vendor):$(cat $P/0000:07:00.0/device)" = 0x8086:0x15d4 ] || { echo "Unexpected hardware at 07:00.0; stopping."; exit 1; }
  for d in $tb; do old_d3[$d]=$(cat $P/$d/d3cold_allowed); done
fi

log=/var/log/suspend-test.log          # plain ext4, not the encrypted home
old_debug=$(cat /sys/power/pm_debug_messages)
old_times=$(cat /sys/power/pm_print_times)
old_con=$(cat /sys/module/printk/parameters/console_suspend)
old_async=$(cat /sys/power/pm_async)
old_level=$(cut -f1 /proc/sys/kernel/printk)

unloaded=0
restore() {
  [ "$unloaded" = 1 ] && modprobe thunderbolt
  for d in "${!old_d3[@]}"; do echo "${old_d3[$d]}" > $P/$d/d3cold_allowed; done
  echo none > /sys/power/pm_test
  echo "$old_debug" > /sys/power/pm_debug_messages
  echo "$old_times" > /sys/power/pm_print_times
  echo "$old_async" > /sys/power/pm_async
  dmesg -n "$old_level"
  echo "$old_con" > /sys/module/printk/parameters/console_suspend
}
trap restore EXIT

if [ "$stage" = sleep ] || [ "$stage" = deep ]; then mode=none; else mode="$stage"; fi
echo "$mode" > /sys/power/pm_test || { echo "Could not select test stage; stopping."; exit 1; }
# Refuse to continue unless the expected mode is really active.
grep -qF "[$mode]" /sys/power/pm_test || { echo "Test mode not active; stopping."; exit 1; }
for d in "${!old_d3[@]}"; do
  echo 0 > $P/$d/d3cold_allowed
  [ "$(cat $P/$d/d3cold_allowed)" = 0 ] || { echo "Could not set $d; stopping."; exit 1; }
done
if [ "$opt" = no-tb-driver ]; then
  root=$(findmnt -no SOURCE /)
  echo "$(date -Is) UNLOADING thunderbolt" >> "$log"; sync
  echo "Unloading the Thunderbolt driver, then checking the disk..."
  modprobe -r thunderbolt || { echo "Could not unload it; stopping."; exit 1; }
  unloaded=1
  sleep 5
  timeout 10 dd if="$root" of=/dev/null bs=1M count=8 iflag=direct status=none || { echo "Disk check failed; stopping."; exit 1; }
  echo "Disk still works."
fi
echo 1 > /sys/power/pm_debug_messages
echo 1 > /sys/power/pm_print_times
echo 0 > /sys/power/pm_async   # one device at a time, so the last message names the culprit
dmesg -n 8                     # show kernel messages on the text screen
echo N > /sys/module/printk/parameters/console_suspend

echo "$(date -Is) START $stage $opt boot=$(cat /proc/sys/kernel/random/boot_id)" >> "$log"
sync
case "$stage" in sleep|deep) echo "Testing '$stage'." ;; *) echo "Testing '$stage'. Should come back in about 5-20 seconds..." ;; esac
echo "SUSPEND-TEST START $stage" > /dev/kmsg
if [ "$stage" = sleep ]; then
  rtcwake -m no -s 40 >> "$log" 2>&1 || { echo "Could not set the wake alarm; stopping."; exit 1; }
  echo "REAL sleep now. Alarm set for 40 seconds."
fi
state=freeze
if [ "$stage" = deep ]; then
  echo deep > /sys/power/mem_sleep
  grep -qF "[deep]" /sys/power/mem_sleep || { echo "Deep sleep not selected; stopping."; exit 1; }
  state=mem
  echo "REAL deep sleep now. No alarm."
fi
echo "$state" > /sys/power/state
rc=$?
{ echo "$(date -Is) RETURNED $stage rc=$rc"; dmesg | sed -n "/SUSPEND-TEST START $stage/h;/SUSPEND-TEST START $stage/!H;\${x;p}"; } >> "$log"
sync
echo "Came back, result code $rc (0 = passed)."
