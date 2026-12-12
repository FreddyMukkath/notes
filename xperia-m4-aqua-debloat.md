# Debloating a Sony Xperia M4 Aqua (E2303) on Android 5.0 without root

*November 2026. E2303 (`tulip`), Vodafone-branded, Android 5.0, firmware 26.1.A.3.111. The bootloader
can't be unlocked (the S1 loader reports no `ROOTING_STATUS`, which Flashtool reads as "unrootable"; checked with [`s1probe.py`](https://github.com/FreddyMukkath/hw-probes)), so
everything here is done over adb, without root.*

## The catch on Android 5.0

The usual `pm disable-user` isn't allowed from the adb shell on 5.0. What works is uninstalling a system
app **for user 0 only**:

```bash
adb -s <serial> shell pm uninstall -k --user 0 <package>
```

The APK stays in `/system`, so this is reversible. The other catch: Android 5.0 has no
`pm install-existing`. To bring an app back, reinstall it from its own `/system` path:

```bash
adb -s <serial> shell pm install -r /system/app/<App>/<App>.apk
```

That can take about 2 minutes and may print `INSTALL_FAILED_DEXOPT`. Check `dumpsys package <package>`
(`User 0: installed=true`) instead of trusting that message.

## Scripts

In [`xperia-m4-aqua/`](xperia-m4-aqua/):

- `debloat.sh <serial>`: fully uninstalls 13 preinstalled third-party apps from `/data` (2015 versions of
  Amazon, Kindle, Dropbox, eBay, Facebook, Vodafone's, an antivirus, ...) and removes 35 system apps for
  user 0: carrier and telemetry services (Vodafone updates, Sony's anonymous data and IDD agent), dead
  Sony services (Xperia Lounge, Sony Entertainment Network, Video Unlimited, Play Anywhere, Podcast,
  Movie Creator, the retail demo), RealVNC remote, Facebook/Twitter integrations, Google extras (Play
  Music, Play Movies, Hangouts, Street View, Docs, the Google app), AR camera effects, a photo editor,
  the office and sketch apps, music plugins and the help app. It keeps the small browser, live wallpapers
  and small Sony apps. Logs to `debloat.log`.
- `restore.sh <serial> <package>...`: puts system apps back as above.
- `baseline_system.txt`, `baseline_user.txt`, `baseline_disabled.txt`: the package lists before
  debloating (304 system packages, 14 preinstalled `/data` apps, 3 disabled), to compare against.

Edit the lists to taste. The `/data` apps don't come back with `restore.sh`: you'd need their APKs.
