# iMac 2017: Windows Boot Manager won't start from rEFInd or GRUB (`0xc00000bb`)

*November 2026. iMac18,2 (21.5", 2017, Intel, no T2) booting macOS Ventura, Windows 10 LTSC and Linux Mint
22.3 from one external USB SSD.*

## The problem

Windows had been cloned from Boot Camp to the SSD, and `bcdboot` had put its boot files on the SSD's EFI
system partition (ESP). Holding Option at power-on and choosing **EFI Boot** started Windows reliably.

Then Linux Mint was installed on the same SSD, sharing that ESP. Afterwards, **EFI Boot opened GRUB**, and
GRUB's Windows entries gave a black screen.

## What had happened (read-only checks)

Checksums of every file on both ESPs, compared with a backup made before the Linux install:

1. Mint's installer had replaced the **fallback loader** `EFI/Boot/bootx64.efi` with its shim (the
   checksum matched `EFI/ubuntu/shimx64.efi`; the strings said "shim 15.8"), and added `fbx64.efi` and
   `mmx64.efi` next to it. The Mac's "EFI Boot" entry is exactly that fallback file.
2. All 139 Windows files in `EFI/Microsoft/`, the BCD store included, were untouched.
3. Windows' own fallback loader had simply been a **copy of `bootmgfw.efi`**, so the original state was
   easy to put back.
4. ⚠️ **Both ESPs (the SSD's and the internal HDD's) had the same FAT volume ID.** `/etc/fstab` mounted
   `/boot/efi` by that `UUID=`, so on some boots Linux could have mounted the *HDD's* ESP, and a GRUB
   update would have written there. The fix is to mount it by `PARTUUID=` instead. The drive letters
   (`sda`/`sdb`) also swapped between boots.

## What didn't work: chaining Windows

**rEFInd** (0.13.2) as the SSD's fallback loader, one menu for all three systems:

- Auto-scan: no Windows entry at all, and GRUB was mislabelled "Boot macOS from Mac SSD".
- Manual entries (`\EFI\Microsoft\Boot\bootmgfw.efi` by PARTUUID): Mint worked, but Windows stopped with

  ```
  Starting bootmgfw.efi
  Using load options ''
  BlInitializeLibrary failed 0xc00000bb
  ```

  (`0xc00000bb` is `STATUS_NOT_SUPPORTED`). macOS started via rEFInd kernel-panicked once.
- A common suggestion is pre-boot memory fragmentation (Microsoft KB4020050) and disabling rEFInd's
  drivers. No drivers were loaded here (rEFInd's own log confirmed it). A minimal config (`textonly`,
  `scanfor manual`, no icons, no log) gave **the same error**.

**Conclusion:** on this Mac, Windows Boot Manager refuses to start when another EFI program launches it,
whether GRUB or rEFInd, even a minimal one. It only starts when the Mac firmware launches it directly. I
didn't find the root cause.

## What I did instead

- Put Windows back as the fallback loader: copy `EFI/Microsoft/Boot/bootmgfw.efi` to
  `EFI/Boot/bootx64.efi` (checksum-verified against the pre-Linux backup). Option → EFI Boot starts
  Windows again.
- rEFInd parked in `EFI/refind/` (not used) so it can be put back with one copy.
- Stop GRUB updates from rewriting the fallback loader: debconf
  `grub2/force_efi_extra_removable=false`.
- `/etc/fstab`: `/boot/efi` by `PARTUUID=`.
- For Linux, two ideas: (1) entries in Windows' own boot menu that point at `\EFI\ubuntu\shimx64.efi` or
  `grubx64.efi` (`bcdedit /copy {bootmgr}`, then `/set {new} path ...`, `bootmenupolicy legacy`); or
  (2) a second small FAT32 ESP on the SSD with rEFInd as its fallback loader, so the Option menu shows two
  "EFI Boot" entries. The first was still being tested when I wrote this.

## Lessons

- Back up every ESP (checksums too) before installing another OS. Comparing checksums found the cause in
  minutes.
- Ubuntu-based installers write to `EFI/Boot/bootx64.efi`. On a Mac that *is* the Option menu entry.
- Check for duplicate FAT volume IDs across ESPs (`blkid`); cloned disks often have them.
- Windows may say a disk with an NTFS-typed Linux partition ("Microsoft basic data") is unformatted and
  offer to format it. Don't accept; fix the type with `sgdisk -t`.

## Undo commands

```bash
# rEFInd back as the fallback loader (from Linux)
sudo cp /boot/efi/EFI/refind/refind_x64.efi /boot/efi/EFI/Boot/bootx64.efi
sudo cp /boot/efi/EFI/refind/refind.conf /boot/efi/EFI/Boot/
# Windows directly again
sudo cp /boot/efi/EFI/Microsoft/Boot/bootmgfw.efi /boot/efi/EFI/Boot/bootx64.efi
```

From Windows (Administrator): `mountvol S: /s`, then copy the same files with `copy /y`, then
`mountvol S: /d`.
