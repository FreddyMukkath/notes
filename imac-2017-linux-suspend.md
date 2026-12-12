# iMac 2017 on Linux: suspend never resumes (Thunderbolt suspected)

*December 2026. iMac18,2 (21.5", 2017), Linux Mint 22.3 (Ubuntu 24.04 base), kernel 7.0, booting from an
NVMe SSD in a USB enclosure on the Mac's USB-C/Thunderbolt 3 port (Intel Alpine Ridge JHL6540).*

## Symptom

Every suspend hangs: the screen goes dark and the Mac never wakes; only a forced power-off gets it back.
The kernel log stops at `PM: suspend entry (deep)`. This happened 3 times out of 3 with S3 (`deep`), and
once with `s2idle` too, so it isn't specific to S3.

## Method: `pm_test`, one stage at a time

The kernel can run a suspend part of the way and come back by itself (`/sys/power/pm_test`), which shows
*where* it fails. [`imac-2017-linux-suspend/suspend-test.sh`](imac-2017-linux-suspend/suspend-test.sh)
does that safely:

- `freezer`, `devices`, `platform`: test stages that return by themselves after about 5 s.
- `sleep`: a real `s2idle` with a 40 s RTC alarm to wake it. `deep`: a real S3, no alarm.
- It turns on `pm_debug_messages` and `pm_print_times`, turns off `pm_async` (devices suspend one at a
  time, so the last message names the culprit), keeps the console on during suspend, and logs to
  `/var/log/suspend-test.log` (not to an encrypted home, which is gone during suspend).
- Options for the Thunderbolt suspect: `keep-tb-power` forbids D3cold on the Alpine Ridge bridges, the
  Thunderbolt controller and the USB-C controller; `no-tb-driver` also unloads the `thunderbolt` driver
  (after checking the boot disk still reads).
- Every setting is restored on exit, and all of them are in RAM only (a reboot resets them). It checks
  for the iMac's exact USB-C controller (`8086:15d4` at `07:00.0`) before touching any PCI device. **The PCI
  addresses are this iMac's: check `lspci` before using it on anything else.**

```bash
sudo bash suspend-test.sh freezer
sudo bash suspend-test.sh devices
sudo bash suspend-test.sh platform [keep-tb-power|no-tb-driver]
```

## Results

| Test | Result |
|---|---|
| `freezer` | passed |
| `devices` | passed |
| `platform` | **hung** (paused ~91 s, then froze while resuming) |
| `platform`, `keep-tb-power` | still froze. Bridges `05:00.0` and `05:02.0` logged `Unable to change power state from D3cold to D0, device inaccessible` |
| `platform`, `no-tb-driver` | **passed** (once) |
| real `s2idle`, `no-tb-driver` | the Mac restarted by itself, nothing logged |
| real `deep`, `no-tb-driver` | never woke, not by key and not by a power-button tap, nothing logged |

So the hang is at the platform stage, and the Thunderbolt/USB-C side, where the boot disk hangs off,
is the main suspect: the bridges can't come back from D3cold, and the only `platform` pass came with the
`thunderbolt` driver unloaded. A real sleep still fails with that, so this isn't solved.

## Workaround

Turn sleep off entirely, so nothing (idle timer, lid, menu) can trigger it:

```bash
sudo systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target
# undo:
sudo systemctl unmask sleep.target suspend.target hibernate.target hybrid-sleep.target
```

Ideas not yet tried: booting from the internal disk instead (to take the USB-C disk out of the picture),
`pcie_port_pm=off`, or a different kernel.
