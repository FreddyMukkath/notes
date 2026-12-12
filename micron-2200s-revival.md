# Reviving a Micron 2200S NVMe SSD whose controller hangs within minutes

*December 2026. A 256 GB Micron 2200S (Dell OEM) had been retired as dead. A full NVMe Format NVM brought
it back, and it then passed a full-drive write and verify.*

## Symptoms

- Works for 1 to 4 minutes after power-on, then an admin command never returns. Linux logs:
  `Admin Cmd opcode 0x6 (Identify) timeout` or `opcode 0x2 (Admin Cmd) QID 0 timeout, reset controller`,
  then `Device not ready; aborting reset, CSTS=0x1` (the controller says it is ready but answers nothing),
  a failed function-level reset, and `Disabling device after reset failure`. The drive is then `dead`
  until power-cycled.
- The same failure in a laptop's internal M.2 slot and in a Thunderbolt 3 enclosure on another computer,
  so it isn't the slot, enclosure or host.
- Already on firmware 22001070, the newest found (it matches Dell's fix for "no drive detected", Dell KB
  000126687). Nothing newer on LVFS.
- SMART looked fine: PASSED, 35 % used, about 43 TB written, 0 media errors, spare 100 %. **But 155 unsafe
  shutdowns**, and the count kept rising with every hang (352, then 354).

## Read-only tests first

A probe that sends only a fixed list of read-only `nvme-cli` queries and refuses any other drive model
([`nvmeprobe.py`](https://github.com/FreddyMukkath/hw-probes/blob/main/nvmeprobe.py) in the `hw-probes` repo):

| Run | APST (power saving) | Result |
|---|---|---|
| one pass | on | all 8 queries fine, but the SMART log took **900 ms** (others 2 to 7 ms), only when waking from PS3 |
| every 30 s | off | hung on round 3 (SMART log, opcode 0x2) |
| every 30 s | on | hung on round 9 (Identify, opcode 0x6) |

So: 3 hangs out of 3, after 1 to 4 minutes of light use, with power saving on or off, on different
commands, at normal temperatures (43 to 46 °C). Not APST, not one bad command, not the enclosure.

## Diagnosis (a best guess)

Corrupt internal FTL/metadata. After each unsafe shutdown, the firmware rebuilds or scans its tables at
power-on, crashes doing it, and that crash is another unsafe shutdown: a loop. The 900 ms SMART read hints at
slow internal work. I put it at roughly 80 % likely; a real controller defect that hasn't shown itself
again is the rest.

## The fix: Format NVM

Nothing on the drive was needed. The drive supports Format but not Sanitize (`oacs 0x17`, `sanicap 0`):

```bash
nvme format /dev/nvmeX --lbaf=0 --ses=1     # user-data erase, all namespaces. ERASES THE DRIVE.
```

It took 12 seconds. Afterwards: critical warning 0, error-log entries unchanged, media errors 0.

## Tests after the format

| Test | Result |
|---|---|
| Read-only queries every 30 s for 40 min | 80 rounds, 640 commands, **0 errors, 0 hangs**. SMART log at most 13 ms (no more 900 ms) |
| Full write + verify of all 238.5 GiB | **Passed in 27.6 min, 0 bad sectors.** Each 4 KiB sector held a unique pattern (random base + its own sector number), so stale or misplaced data would show, not just I/O errors |

Numbers from the full run, in an ACASIS TBU405Pro Thunderbolt 3 enclosure:

- Write: about 550 MB/s for the first ~28 GiB (SLC cache), then 140 to 220 MB/s (the drive's own TLC
  limit; the 256 GB model has few dies).
- Verify (read): about 426 MB/s. Raw sequential reads: 814 MB/s with 1 MiB requests, 1.4 GB/s with deep
  queues. That ceiling was on the host side (more parallel readers made it slower), not the drive.
- Temperature: peak 80/80/85 °C (composite, sensor 1, sensor 2), under the drive's 82 °C composite warning;
  it never throttled. The enclosure needs better cooling for long transfers.

## Setting it up for use

- TRIM the whole drive first (`blkdiscard`). After a full write test every block counts as in use, so
  without it the spare area isn't free.
- One exFAT partition of 210 GiB, leaving about 12 % unpartitioned as extra room for garbage collection
  and wear levelling.
- **Always eject before unplugging.** Unsafe power loss is the likely cause of the original damage.
- If it hangs again (`CSTS=0x1` in `journalctl -k`), retire it for good.

## Drive facts

Micron 2200S 256 GB, M.2 2280, PCIe Gen3 x4, model MTFDHBA256TCK (Dell DP/N 0WGFH4), PCI ID `1344:5410`,
NVMe 1.2.1, MDTS 512 KiB, 5 power states (PS3 entry 10 ms / exit 2.5 ms, PS4 entry 50 ms / exit 175 ms),
host-controlled thermal management, warning 82 °C, critical 85 °C. Spec: up to 3,000 MB/s read, 1,050 to
1,600 MB/s write ([Micron 2200 product brief](https://micron.com/content/dam/micron/global/public/products/product-flyer/2200-pcie-nvme-ssd-product-brief.pdf);
[Notebookcheck](https://www.notebookcheck.net/Micron-2200S-256GB-SSD-Benchmarks.515902.0.html) measured
about 2,900 / 1,100 MB/s for this model).
