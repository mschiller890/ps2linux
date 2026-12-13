# Boot chain

What runs, in order, from the FMCB menu to the shell prompt.

| Stage | Runs from | Does |
|---|---|---|
| FMCB menu | memory card | entry `Linux (Kernelloader)` → `mass:/PS2NS/KLOADER.ELF` |
| kernelloader 3.0 | `E:\PS2NS\` | reads `CONFIG.TXT`, loads kernel + initrd, passes `KernelParameter` |
| `VMLINUX.GZ` | `E:\PS2NS\` | Linux 2.4.17_mvl21 (PAL), framebuffer console on tty1 |
| `INITRD-SHELL.GZ` | `E:\PS2NS\` | ext2 image whose `/sbin/init` is a shell script — this is the whole trick |
| initrd script | RAM | mounts everything read-write, runs the config scripts, `pivot_root` |
| `/sbin/init` | `DISC.BIN` | sysvinit 2.02 → `rcS` → login script → shell |

`INIT: version 2.02 booting` is the proof that the handover worked: that string
comes from the init inside `DISC.BIN`, not from the initrd.

## Kernel parameters

`CONFIG.TXT` in `E:\PS2NS\`:

```
KernelParameter=ramdisk_size=16384 cdrom=/dev/sda1 newroot=/cdrom/PS2NS/DISC.BIN
```

| Parameter | Meaning |
|---|---|
| `ramdisk_size=16384` | 16 MB for the initrd |
| `cdrom=` | block device to mount as `/cdrom` (the FAT stick; `sda1` is the only one) |
| `newroot=` | path of the ext2 image inside that filesystem |
| `autostart=N` or `n` | countdown, or wait for Return before doing anything |
| `nopivot=1` | stop at a shell right before `pivot_root` (see `CONFIG-SHELL-NOPIVOT.TXT`) |

## Markers printed by the initrd

Each step announces itself so the last line on screen identifies the stall:

```
initrd[0]: init parsed and running
initrd[1]: proc mounted
initrd[2]: mounting /dev/sda1 rw on /cdrom
initrd[3]: /cdrom mounted
initrd[4]: FAT write test 4 KiB on /cdrom
initrd[5]: FAT write ok
initrd[6]: FAT test cleaned up
initrd[7]: mounting root image rw (sync)
initrd[9]: root image is mounted
ROOT is READ-WRITE - changes will be kept.
initrd[10]: write test 64 KiB through loop
initrd[11]: 64 KiB written
initrd[12]: test file removed and synced
initrd[13]: running PS2NS/TOOLS/init-config.sh
initrd[14]: init-config.sh returned
initrd[15]: synced
initrd[16]: installing tools
initrd[17]: tools step done
initrd[18]: /newroot/oldroot present
initrd[19]: pivot_root /newroot /newroot/oldroot
initrd[20]: exec /sbin/init
```

`init-config.sh` on the stick prints `cfg[N]:` lines between `[13]` and `[14]`,
so a hang inside the config step is still localised.

## Why both mounts are `sync`

On 2.4 a dirty page written through a loop device into a file on vfat can
deadlock: the writeback needs the vfat lock held by the very process waiting for
it. `-o rw,sync` makes every write synchronous, which is slow (USB 1.1) but
cannot get stuck. Both mounts use it:

```sh
mount -t vfat -o rw,sync /dev/sda1 /cdrom
mount -t ext2 -o loop,rw,sync /cdrom/PS2NS/DISC.BIN /newroot
```

## Write tests

Two tests run before anything is trusted:

1. 4 KiB to `/cdrom` (plain FAT write)
2. 64 KiB to `/newroot` (write *through* the loop device into the FAT file)

If the ext2 mount fails, the initrd clears the `s_state` field at byte 1082 of
`DISC.BIN` (ext2's "cleanly unmounted" flag, set to `0x0001`) and retries. That
is what a pulled stick costs on the next boot.

## What `init-config.sh` writes

Runs once per boot from `E:\PS2NS\TOOLS\`, so it can be edited without rebuilding
anything:

| Target | Content |
|---|---|
| `/fastboot` | empty flag |
| `/etc/fstab` | `/dev/root`, swap, `ps2mc00/10`, `sda1`, `/proc`, `/proc/bus/usb` |
| `/etc/liveconfig` | `LOGINSCRIPT=winns` or `LOGINSCRIPT=/etc/shellonly` |
| `/etc/xmode` | empty (no X) |
| `/etc/shellonly` | the login banner and the shortcut list |
| `/etc/rcS.d`, `/etc/rc2.d` | network/NFS/SSH/HTTP services renamed to `off-*` (14 of them), plus `S20modutils`, `S55depmod` and `S30checkroot.sh` |

Disabling `S20modutils`/`S55depmod` is what stops `Calculating module
dependencies` — nothing on this system needs `modules.dep`.

## What `boot.sh` does

Copies `ps2fetch` and `neofetch` into `/usr/local/bin` and removes the retired
`pfetch`. The initrd has no `cmp` applet, so it uses a version marker instead of
comparing files: bump `V` in `tools/boot.sh`, and the next boot finds no
`/etc/ps2tools-<V>` and reinstalls.

## The msh constraint

The initrd's `/bin/sh` is BusyBox v0.60.5 **msh** (2003), not ash. It has no
function definitions, no `{ }` groups, no `elif`, no `$(( ))`, no `${x%y}`, no
`[[ ]]`. Such a construct is rejected while parsing, so not a single line runs:

```
syntax error
Kernel panic: Attempted to kill init
```

Everything executed by the initrd must stay within `if/then/else/fi`, `[ ]`,
`case`, `||`, `&&`, `echo`, `printf`, `dd` and redirections. That applies to:

- `src\init-shell.sh`, `src\init-rw.sh`
- `tools\init-config.sh`, `tools\boot.sh`

`ps2fetch` and `neofetch` run *after* `pivot_root` under the image's bash and
are not affected.

`build.ps1` scans those four files and refuses to build if one of these
constructs appears outside a comment.

## Rebuilding

`patch-initrd.ps1` replaces `/sbin/init` in the ext2 image by rewriting the
inode's direct blocks. Constraints:

- the stock image has **4096 bytes** for that file (current scripts: 3407–3409)
- only direct blocks are supported (fine at this size)
- the ext2 filesystem is not resized or re-created, so the rest of the initrd
  stays byte-identical

`build.ps1` always starts from `images\rollback\INITRD-STOCK.GZ`, so builds are
reproducible: two runs produce identical files (the patcher deliberately does
not touch ctime/mtime).
