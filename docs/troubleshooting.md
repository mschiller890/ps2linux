# Troubleshooting

Start from the last line on screen. The initrd prints `initrd[N]:` markers and
`init-config.sh` prints `cfg[N]:` markers, so the last number tells you where it
stopped ([full list](boot-chain.md)).

## Boot problems

| Last thing on screen | Cause | What to do |
|---|---|---|
| `syntax error` then `Kernel panic: Attempted to kill init` | a construct msh cannot parse; nothing printed at all before it | fix `src\init-*.sh` / `tools\*.sh`, run `build.ps1` — it scans for this and refuses to build |
| `initrd[0]` never appears | the initrd is not being used, or the kernel did not start it | check `InitrdFileName` in `E:\PS2NS\CONFIG.TXT` |
| `initrd[4]` / `[5]` FAT WRITE FAILED | the stick is write-protected, full, or the USB path is flaky | re-seat the stick, check the write-protect switch, boot again |
| `initrd[7]` / `[8]` rw mount failed | ext2 image dirty after an unclean pull | it retries automatically after clearing `s_state`; if both attempts fail the image is damaged — restore `DISC.BIN` from a backup |
| `initrd[10]` / `[11]` WRITE TEST FAILED | loop-over-vfat write stalls | power off, retry; if it repeats, the stick is failing |
| `initrd[13]` / `[14]` | `TOOLS\init-config.sh` hung or errored | the script is on the stick — you can fix it from the PC, no rebuild needed |
| `initrd[19]` | `pivot_root` failed | `/newroot/oldroot` is missing inside `DISC.BIN`; the initrd drops to a shell, inspect with `ls /newroot` |
| `initrd[20]` then nothing | kernel handed over, `/sbin/init` in the image is the problem | boot `CONFIG-SHELL-NOPIVOT.TXT`, then check `/newroot/sbin/init` |
| `INIT: version 2.02 booting` then silence | userspace is up, a service is slow | next section |

`nopivot=1` (`CONFIG-SHELL-NOPIVOT.TXT`) stops at a shell before `pivot_root`,
with `/newroot` mounted:

```sh
cat /newroot/etc/fstab
/bin/busybox ls /newroot/sbin
exec /sbin/init        # continue a normal boot from here
```

## `Calculating module dependencies` hangs

That is `depmod -a` from `/etc/init.d/modutils`, walking `/lib/modules` on a
USB 1.1 stick and writing back with `sync` mounts. It is slow, not hung: give it
up to ~10 minutes once.

Liveness checks: tap Caps Lock (LED toggles = kernel alive), watch the stick LED.

After the first successful boot, `init-config.sh` has already disabled
`S20modutils`, `S20module-init-tools` and `S55depmod`, so it never runs again.
If it still appears, `TOOLS\init-config.sh` is not being executed — check for the
`cfg[8]` line during boot.

## NetSurf took over the screen

`Ctrl+Q` (or File → Quit) returns to the login script. `Ctrl+Alt+F2` may give a
second getty; `Ctrl+Alt+F1` brings tty1 back.

## `df -h /` shows almost nothing free

The image is ~1.8 GB with only a few MB free. Either accept a read-mostly system
or free space:

| Candidate | Size |
|---|---|
| `/usr/local/bin/xmame.x11` | ~54 MB |
| `/usr/local/bin/ecasound` | ~37 MB |
| `/usr/local/bin/dosbox` | ~17 MB |

`ps2fetch` prints a warning below 10 MB free.

## `ps2fetch` logo looks like noise

The console is not UTF-8. If you see three junk glyphs per box character, the
script is printing UTF-8 box drawing — the default must be the CP437 variant:

```sh
ps2fetch              # CP437, correct on the console
ps2fetch --ascii      # plain + - |, always safe
ps2fetch --utf8       # only for xterm/ssh
```

When measuring the logo, remember `awk` counts **bytes**: a correct 49-column
UTF-8 row measures 125 bytes.

## No disc / `ps2cdvd: illegal media`

The drive rejects the media (or the disc is a DVD-R the laser does not like).
Nothing in this setup needs a readable disc — `DISC.BIN` is on the stick.

## 1080i / 720p

Not available. `ps2fb` has a fixed mode table; 1080i on PS2 is a GS CRTC trick
with a ~640×540 framebuffer, not a framebuffer the kernel can hand you. Check
what your build offers with:

```sh
setcrtmode          # prints the modes it accepts
fbset -i
dmesg | grep -i ps2fb
```

`winns1920x1080`, `winns1280x720`, `winns1024x768` exist as wrappers, but the
framebuffer behind them stays 640×480 unless the mode table allows more (VGA
monitor + `vesa,800x600` style modes).

## Pulled the stick without `sudo poweroff`

The next boot clears ext2's dirty flag and remounts, which usually works. The
risk is a half-written image, so always shut down cleanly:

```sh
sudo poweroff
```

Wait for the console to stop printing and the stick LED to go dark.

## Rebuilding after a change

```powershell
powershell -ExecutionPolicy Bypass -File .\build.ps1
```

It re-checks the msh subset, rebuilds both images from the pristine
`images\rollback\INITRD-STOCK.GZ`, verifies `/sbin/init` round-trips, and syncs
to the stick. `-NoCopy` builds only, `-Drive F` targets another letter.
