# PS2 Linux from a USB stick

Persistent (writable-root) Linux on a **PAL fat PS2, SCPH-50004**, booted from a
FAT32 USB stick via Free McBoot → kernelloader. No network adapter, no hard
disk, no modchip, no Linux PC required.

The point of this setup is the last word: **persistent**. Changes survive a
reboot, because the root filesystem is an ext2 image (`DISC.BIN`) loop-mounted
from inside the FAT32 stick.

```
FMCB  ->  "Linux (Kernelloader)"  ->  KLOADER.ELF  ->  KCONFIG: CONFIG.TXT
      ->  VMLINUX.GZ (2.4.17)  +  INITRD-SHELL.GZ
      ->  initrd: mount stick rw, loop-mount DISC.BIN rw, pivot_root
      ->  /sbin/init  (sysvinit 2.02)  ->  shell prompt
```

About 20 seconds from the FMCB menu to a prompt; the first boot of a fresh
image is slower because `depmod` runs once (it is disabled afterwards).

## Quick start

On the PC, with the stick attached (no admin rights needed):

```powershell
powershell -ExecutionPolicy Bypass -File .\build.ps1
```

That rebuilds both boot images, verifies them, and syncs everything to `E:\`
(use `-Drive F` for another letter, `-NoCopy` to build only). It never touches
`PS2NS\CONFIG.TXT` or `PS2NS\DISC.BIN`, so an interrupted run cannot brick the
boot.

On the console:

```
sudo poweroff      # always, before pulling the stick
```

```sh
ps2fetch           # system summary + PS2 logo
winns              # NetSurf browser
df -h /            # free space
```

## Layout

| Path | What it is |
|---|---|
| `build.ps1` | rebuild + verify + sync. The only command you normally need. |
| `configs\` | `CONFIG-*.TXT` boot config variants (copied to the stick, never over the active `CONFIG.TXT`) |
| `images\` | `INITRD-SHELL.GZ`, `INITRD-RW4.GZ` |
| `images\rollback\INITRD-STOCK.GZ` | pristine original initrd; every build starts from it |
| `src\` | the init scripts that live *inside* the images |
| `scripts\` | `make-usb.ps1` (rebuild the stick from SourceForge), `patch-initrd.ps1` (replace `/sbin/init` in an ext2 initrd without Linux) |
| `tools\` | what ends up in `/usr/local/bin`: `ps2fetch`, `neofetch`, `boot.sh`, `init-config.sh` |
| `docs\` | [boot chain](docs/boot-chain.md), [troubleshooting](docs/troubleshooting.md) |
| `README-LINUX.txt` | full manual, plain text (the copy that ships on the stick) |

## Boot configs

| File | Kernel | Initrd | Result |
|---|---|---|---|
| `CONFIG-SHELL.TXT` | 2.4.17 | `INITRD-SHELL.GZ` | **active**: writable root + shell prompt, `winns` starts NetSurf |
| `CONFIG-SHELL-NOPIVOT.TXT` | 2.4.17 | `INITRD-SHELL.GZ` | stops at a shell *before* `pivot_root` (debugging) |
| `CONFIG-NETSURF.TXT` | 2.4.17 | `INITRD-RW4.GZ` | writable root, NetSurf starts by itself |
| `CONFIG-2.6-SHELL.TXT` | 2.6.35.4 | stock `initrd_v11.gz` | read-only root, BusyBox shell (rescue/testing) |

To switch, copy the wanted file over `E:\PS2NS\CONFIG.TXT` (in wLaunchELF:
`mass:/PS2NS/CONFIG-*.TXT` → `mass:/PS2NS/CONFIG.TXT`). The stock read-only
config is still on the stick as `CONFIG-READONLY.TXT`.

## Requirements

- PS2 SCPH-50004 (or any FMCB-capable model with USB and a working FMCB card)
- FAT32 USB stick, ~4 GB is plenty
- Free McBoot already installed on the memory card
- On the PC: Windows PowerShell 5.1+ and 7-Zip (`7z` on `PATH`, in
  `C:\Program Files\7-Zip`, or via scoop)

## Rules that keep it working

1. **`sudo poweroff` before pulling the stick.** `DISC.BIN` is ext2 inside a
   FAT32 file; an unclean pull sets the ext2 dirty flag and the next boot has to
   repair it on the way up.
2. **Never edit `images\*.GZ` by hand.** `build.ps1` regenerates them from `src\`
   and the pristine `INITRD-STOCK.GZ`.
3. **Init scripts must stay in the msh subset.** The initrd's `/bin/sh` is
   BusyBox v0.60.5 **msh**: no functions, no `{ }`, no `elif`, no `$(( ))`, no
   `${x%y}`. One of those and PID 1 dies with `Kernel panic: Attempted to kill
   init` before anything prints. `build.ps1` checks this and refuses to build;
   details in [docs/boot-chain.md](docs/boot-chain.md).
4. **The console is not UTF-8.** That is why `ps2fetch` prints CP437 box bytes,
   not `─│┌┐`.
5. **`/` has about 4 MB free.** Treat the system as read-mostly; large installs
   will fail with `ENOSPC`.

## Known limits

| Limit | Why |
|---|---|
| no 1080i / 720p | `ps2fb` has a fixed mode table (640×480, 800×600 with VGA...); 1080i on PS2 is a GS trick with a 640×540 framebuffer, not a Linux mode |
| no CD/DVD | `ps2cdvd: illegal media` on this drive |
| no X / Window Maker on 2.4 | the 2.4 image has no X server; only framebuffer console + NetSurf |
| slow writes | both filesystems are mounted `sync` to avoid the 2.4 loop-over-vfat deadlock |
| no ext2 partition root | would need Linux tooling on the PC; the loop-mounted image avoids that |
