# Notes from the workbench

[![checks](https://github.com/FreddyMukkath/notes/actions/workflows/checks.yml/badge.svg)](https://github.com/FreddyMukkath/notes/actions/workflows/checks.yml)

Write-ups of hardware problems I worked through, for anyone who hits the same thing.

| Note | In short |
|---|---|
| [Reviving a Micron 2200S NVMe SSD](micron-2200s-revival.md) | Controller hung within minutes of every power-on; a full NVMe Format NVM fixed it; full-drive write/verify passed |
| [iMac 2017: Windows Boot Manager won't start from rEFInd or GRUB](imac-2017-windows-bootmgr-chain.md) | `BlInitializeLibrary failed 0xc00000bb` when chained; how a Linux install broke "EFI Boot", and the duplicate ESP volume ID trap |
| [iMac 2017 on Linux: suspend never resumes](imac-2017-linux-suspend.md) | Staged `pm_test` method and script; the Thunderbolt/USB-C side is the suspect |
| [Debloating a Sony Xperia M4 Aqua on Android 5.0](xperia-m4-aqua-debloat.md) | `pm uninstall -k --user 0` without root, and how to undo it when `install-existing` doesn't exist |

Use any of it at your own risk, on hardware you own. The scripts are examples from one machine; read them
before running them.

## Licence

The notes are under CC BY 4.0, the scripts under the MIT licence: see `LICENSE`.

Written with Claude Code (Anthropic) as a pair.
