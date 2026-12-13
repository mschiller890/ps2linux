PS2 LINUX FROM USB  -  SCPH-50004 (PAL, v9) + Free McBoot (FMCB)
==================================================================
Prepared: 2026-12-13     Variant: PERSISTENT (writable root)
This stick is both a FMCB installer and a Linux boot stick. Linux now keeps
your changes across reboots.


0. IF LINUX DOES NOT BOOT ANY MORE (read this first)
----------------------------------------------------
The stock, known-good boot is still on the stick. To go back to it:
  - on the PC: copy  E:\PS2NS\CONFIG-READONLY.TXT  over  E:\PS2NS\CONFIG.TXT
    (same thing as restoring E:\PS2NS\CONFIG.TXT.orig)
  - or in wLaunchELF: copy mass:/PS2NS/CONFIG-READONLY.TXT to
    mass:/PS2NS/CONFIG.TXT (overwrite)
Nothing else was changed; the original initrd (INITRD.GZ) is still there and
the FMCB installer on the stick is untouched.


1. WHAT IS ON THE STICK
-----------------------
/ (root)                FMCB v1.966 installer files (unchanged), plus:
  FREEMCB.CNF           FMCB config with the "Linux (Kernelloader)" entry
  README-LINUX.txt      this file

PS2NS/                  READY-TO-RUN LINUX
  KLOADER.ELF           kernelloader 3.0 - boot loader that starts Linux
  CONFIG.TXT            active config: uses the persistent initrd
  CONFIG.TXT.orig       pristine copy of the original config
  CONFIG-READONLY.TXT   config that boots the original read-only system
  VMLINUX.GZ            Linux kernel 2.4.17_mvl21 (PAL)
  INITRD-SHELL.GZ       active initrd: mounts DISC.BIN rw, then a shell prompt
  INITRD-RW4.GZ         same, but NetSurf starts by itself
  INITRD.GZ             original initrd (read-only root + unionfs RAM overlay)
  DISC.BIN              ext2 root filesystem image (1.75 GiB, a few MB free);
                        now mounted read-write -> this is where changes live

LINUX/                  EXTRA KERNELS / TOOLS FOR YOUR OWN ("CUSTOM") LINUX
  kloader/kloader3.0.elf                    standalone kernelloader 3.0
  kernel-2.6.35.4/vmlinux_v11.gz            Linux 2.6.35.4 (tested on SCPH-50004)
  kernel-2.6.35.4/initrd_v11.gz             BusyBox ramdisk (boots to a shell)
  kernel-2.4.17/vmlinux_fat_and_slim_v4.gz  2.4.17 kernel (fat + slim PS2)
  kernel-2.4.17/initrd.gz                   matching testing ramdisk
  modules/...modules-v11.tar.bz2            kernel modules for 2.6.35.4
  persistent/initrd.usb2.gz                 initrd that boots a root from USB
  persistent/blackrhino_baseimage-1.0.tar.gz  BlackRhino base rootfs (tar)
  docs/                                     readmes, init script, patcher,
                                            original configs, SHA256SUMS.txt


2. REQUIREMENTS
---------------
- SCPH-50004 with a memory card that has FMCB installed (v1.9x).
- A PS2 disc in the drive, tray closed (kernelloader can freeze otherwise).
- USB keyboard (strongly recommended); mouse optional. PS2 has two USB ports,
  use a hub if you want keyboard + mouse + this stick.
- This stick in one of the PS2 USB ports. PS2 is USB 1.1: slow.


3. BOOT LINUX
-------------
1) Put a disc in the tray and close it.
2) Plug the USB keyboard (and mouse) into the PS2.
3) Plug this USB stick into the PS2.
4) Power on and wait for the FMCB menu, choose "Linux (Kernelloader)".
   If the entry is missing: start wLaunchELF and run mass:/PS2NS/KLOADER.ELF.
5) kernelloader reads PS2NS\CONFIG.TXT and starts Linux after 3 s. Press a
   key / pad button during the countdown to stop it and change files/options.
6) The screen should say "Root is writable - changes will be kept." and then
   Linux boots into the NetSurf 3.1 browser (PAL build).
     F12     = quit NetSurf, you get a shell
     Ctrl+D  = start NetSurf again
7) Power off with a short press on the power button and wait. Do not pull the
   stick while Linux is running.


4. IF FMCB IS NOT INSTALLED YET
-------------------------------
You need to run homebrew once (exploit, modchip, a FMCB card, or FreeDVDBoot
with a burned DVD-R). Then run mass:/FMCBInstaller.elf, choose Install, target
mc0:/ or mc1:/. The bundled INSTALL\SYS-CONF\FREEMCB.CNF already has the Linux
entry (original kept as FREEMCB.CNF.orig).

If FMCB is already installed but the entry is missing:
  a) copy E:\FREEMCB.CNF to mc0:/SYS-CONF/FREEMCB.CNF (back up the old file), or
  b) add it in "Free MCBoot Configurator": name "Linux (Kernelloader)",
     path "mass:/PS2NS/kloader.elf".
Equivalent lines:
  name_OSDSYS_ITEM_6 = Linux (Kernelloader)
  path1_OSDSYS_ITEM_6 = mass:/PS2NS/kloader.elf


5. PERSISTENCE - WHAT IS SAVED, WHAT IS NOT
-------------------------------------------
How it works now: the patched initrds (INITRD-SHELL.GZ, INITRD-RW4.GZ) mount
read-write and mounts PS2NS/DISC.BIN (ext2) read-write through a loop device.
There is no RAM overlay any more, so every write goes into DISC.BIN and
survives a reboot: files, bookmarks, /etc changes, apt-get installs, your
home directory, NetSurf cache, everything.

Good to know:
- Free space inside the root image: only a few MB (check with "df -h /").
  When it fills up, delete logs/caches or unused files; a full root = crash.
- No swap. A swap partition cannot live on FAT32, and this kernel cannot swap
  to a loop file, so heavy pages can still run out of memory. Closing NetSurf
  tabs helps.
- Do not power off during writes if you can avoid it. ext2 has no journal; an
  unclean shutdown can need a filesystem check. Booting may then stop at
  "fsck /" style messages. Fix on a Linux PC (e2fsck -f DISC.BIN) or restore a
  pristine DISC.BIN, or revert to the read-only config (section 0) which does
  not touch the image.
- The image was 1.75 GiB and is not grown automatically. Growing it needs a
  Linux PC (append zeros to DISC.BIN, then resize2fs). Still FAT32 (4 GiB file
  limit), so 3.5 GiB is the practical maximum for the image.
- The first boot after this change may take a bit longer (sysvinit writes its
  state into the image).

Revert to the original read-only system: section 0.


6. CUSTOM LINUX (your own kernel / initrd)
------------------------------------------
Option A - let the normal FMCB entry boot your files: edit PS2NS\CONFIG.TXT
(backup!) e.g.
    KernelFileName=mass0:LINUX/kernel-2.6.35.4/vmlinux_v11.gz
    InitrdFileName=mass0:LINUX/kernel-2.6.35.4/initrd_v11.gz
    KernelParameter=ramdisk_size=16384 video=ps2fb:pal,640x480 console=tty0
    Auto Boot=3
  Do not mix the live root parameters (cdrom/newroot) with a BusyBox ramdisk.

Option B - choose at boot in kernelloader: stop autoboot, then
    Advanced Menu -> Select Kernel    -> USB (mass0:) -> vmlinux.gz
    Advanced Menu -> Select RAM disc  -> USB (mass0:) -> initrd.gz
    Configuration Menu -> Edit Kernel Parameter
    Advanced Menu -> Save Config on MC0

Included kernels:
- vmlinux_v11.gz + initrd_v11.gz (Linux 2.6.35.4): 32-bit framebuffer, USB
  storage/keyboards, network (fat PS2 + adapter), gamepad, ext3, RTC; tested
  on SCPH-50004. initrd_v11 is a BusyBox ramdisk giving a root shell. Modules:
  LINUX\modules (tar -C / -xjf ... ; depmod -a).
- vmlinux_fat_and_slim_v4.gz + initrd.gz (2.4.17): older, very compatible.

Building your own kernel needs a Linux host (ps2dev toolchain + kernel tree);
see LINUX\docs\readme_linux_2.6_test_v11.txt.


7. WHY THERE IS NO ext2 PARTITION / SWAP (and how to get one)
-------------------------------------------------------------
You allowed a reformat, but this Windows session has no administrator rights
and Windows cannot create ext2/ext3 filesystems, so the stick was not
repartitioned. The current setup gives you persistence without touching the
partition table, and keeps the FMCB installer + known-good live system.

The classic layout is still possible:
  partition 1: FAT32 (~2 GB) for KLOADER.ELF + kernel + initrd + CONFIG.TXT
  partition 2: ext2 (~12 GB) root filesystem
  partition 3: swap (1 GB)
Then boot 2.4.17/2.6.35.4 with newroot=/dev/sda2 (swap as /dev/sda3).
It needs a Linux PC (or an elevated session with WSL/QEMU):
  1. fdisk/sfdisk: create the three partitions
  2. mkfs.vfat -F32 /dev/sdX1 ; mkfs.ext2 -I 128 /dev/sdX2 ; mkswap /dev/sdX3
  3. copy the root filesystem to /dev/sdX2 (e.g. dd the 1.75 GiB DISC.BIN
     onto it and run resize2fs, or unpack Debian lenny / BlackRhino base)
  4. put KLOADER.ELF, VMLINUX.GZ, INITRD.GZ and a CONFIG.TXT on /dev/sdX1
  5. newroot=/dev/sda2 (and swapdevice=/dev/sda3 if the initrd supports it)
This wipes the stick, FMCB installer included. Step-by-step Debian recipe:
  https://gist.github.com/ABelliqueux/8c3602fcbe1e0a7e44a0d0b0fc107f96
Downloads: https://sourceforge.net/projects/kernelloader/files/
A fat PS2 with network adapter + IDE disk is better for a persistent system
than USB 1.1 (the kernel has APA/HDD support).


8. TROUBLESHOOTING
------------------
- Freeze after starting kernelloader: no readable disc in the drive.
- Autoboot too fast: hold a pad button / press a key at start.
- "WARNING: read-write mount failed, booting read-only": persistence is off
  for this boot (the FAT or the image could not be mounted rw). Revert to the
  read-only config (section 0) and check the stick on the PC.
- Wrong kernel boots (old settings on the MC): delete mc0:/kloader/config.txt
  in wLaunchELF (or the whole mc0:/kloader folder), then select files
  manually, or load PS2NS/CONFIG.TXT.
- Out of sync / black screen: in kernelloader press F8 (PAL) or F1 (auto).
- "Out of memory" in the browser: normal on 32 MB; close tabs, lower the
  resolution in kernelloader.
- Disk full in Linux: "df -h /", remove /var/log files, ~/.netsurf cache,
  apt archives (/var/cache/apt/archives).
- Boot stops after a power loss: revert to read-only config (section 0), or
  fsck the image on a Linux PC: e2fsck -f PS2NS/DISC.BIN.


9. FILES, VERSIONS, VERIFICATION
--------------------------------
- FMCB v1.966 (2019-04-13) installer; only FREEMCB.CNF was extended.
- kernelloader 3.0 - sourceforge.net/projects/kernelloader
- PS2 Live Linux USB v5 (PAL, NetSurf 3.1)
- Kernel 2.4.17_mvl21 (live) / 2.6.35.4 (extra)
- INITRD-SHELL.GZ / INITRD-RW4.GZ = INITRD.GZ with /sbin/init replaced by the
  scripts in LINUX\docs (done by LINUX\docs\patch-initrd.ps1; INITRD.GZ untouched)
SHA256: LINUX\docs\SHA256SUMS.txt


10. KERNEL 2.6.35.4 (SECOND KERNEL, OPTIONAL)
---------------------------------------------
Newer kernel (2010) instead of the live 2.4.17: better USB, ext3, RTC,
framebuffer and network support. This is a separate, read-only rescue
environment, not the persistent system.

Ready-made configs on the stick (copy over PS2NS\CONFIG.TXT):
  CONFIG-2.6-SHELL.TXT 2.6.35.4 + the vendor's own BusyBox ramdisk
                       (no root mounted: just a rescue shell)
  CONFIG-NETSURF.TXT   back to 2.4.17 + NetSurf (the known-good setup)
  CONFIG-SHELL.TXT     2.4.17 + shell only
  CONFIG-SHELL-NOPIVOT.TXT  2.4.17 shell, stops at a shell BEFORE
                       pivot_root (diagnostics only)

There is no persistent 2.6 root: only the 2.4 initrd mounts DISC.BIN.

Kernel parameters used:
  ramdisk_size=16384 video=ps2fb:pal,640x480 console=tty0
Other modes: video=ps2fb:ntsc / vesa,800x600 / pal,640x240 ...

Modules (only needed for extras like sound or WLAN). They unpack to ~120 MB,
so they do not fit in the image as it is:
  tar -C / -xjf LINUX/modules/linux-2.6.35.4-mipsel-ps2-modules-v11.tar.bz2
  depmod -a


11. SMALL TOOLS (PS2NS\TOOLS)
-----------------------------
  ps2fetch         tiny neofetch-style summary, pure sh (recommended)
  neofetch         neofetch (needs bash)
  boot.sh          called by the initrd: copies the tools into
                   /usr/local/bin on the first boot, then does nothing
  init-config.sh   writes /etc/fstab, /etc/liveconfig, the login script and
                   disables the 14 network/NFS services. Called by the
                   initrd, so it can be edited without rebuilding anything.

ps2fetch logo modes
  ps2fetch              CP437 semigraphics - default, correct on the console
  ps2fetch --utf8       UTF-8 box drawing - xterm, ssh, modern terminals
  ps2fetch --ascii      plain + - | - any font, any codepage
  PS2FETCH_LOGO=ascii ps2fetch        same as --ascii, for a script

The three glyphs are always 15 columns each: 15 + 2 + 15 + 2 + 15 = 49.
If you measure the logo with awk and the numbers look wrong, remember that
awk counts BYTES: a UTF-8 "---" is three bytes per dash, so a correct
49-column utf8 row measures 125 bytes. The CP437 default is one byte per
column, so there bytes == columns == 49.

The console is not UTF-8. Printing U+2500 there shows three junk glyphs,
which is why the default is not utf8. Do not "improve" the default.

What the info lines do when something is missing
  OS      /etc/os-release PRETTY_NAME, else /etc/issue with getty escapes
          expanded (\s -> Linux), so it reads "BlackRhino GNU/Linux 1.0"
          instead of "BlackRhino GNU/ 1.0 \n \l"
  Shell   $SHELL, else BASH_VERSION/ZSH_VERSION, else /proc/$$/exe, else sh
          (it never prints the script name from $0)
  TTY     "none" when stdout is not a terminal - "not a tty" is never shown
  Warning appears when less than 10 MB is free on /


12. IF THE BOOT STOPS (verbose markers)
---------------------------------------
The 2.4 initrd prints a marker before and after every step:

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
  cfg[4]: writing /etc/fstab
  cfg[8]: disabling network/NFS boot services
  cfg[10]: sync done - config complete
  initrd[14]: init-config.sh returned
  initrd[16]: installing tools
  initrd[18]: /newroot/oldroot present
  initrd[19]: pivot_root /newroot /newroot/oldroot
  initrd[20]: exec /sbin/init

The LAST marker on screen is the step that hangs - take a photo of it.
  stops at 4/5    -> plain FAT writes stall: the USB write path is broken
  stops at 7/8    -> the ext2 image cannot be mounted rw
  stops at 10/11  -> the 64 KiB write through the loop device stalls
  stops at 13/14  -> init-config.sh (TOOLS\init-config.sh on the stick)
  stops at 19     -> pivot_root
  stops at 20     -> kernel handed over, the problem is in /sbin/init


13. "SYNTAX ERROR" + "Kernel panic: Attempted to kill init"
-----------------------------------------------------------
The initrd's /bin/sh is BusyBox v0.60.5 msh - not ash, not bash. msh has no
function definitions, no { } groups, no elif, no $(( )) and no ${x%y}. One
such construct makes msh print "syntax error" before a single line runs,
PID 1 dies and the kernel panics with nothing else on screen.

So everything the initrd executes must stay in the plain subset:
  init-shell.sh / init-rw.sh, TOOLS\init-config.sh, TOOLS\boot.sh
Allowed: if/then/else/fi, [ ], case, ||, &&, echo, printf, dd, redirections.

The tools in /usr/local/bin are a different story: they run under the image's
bash after pivot_root, so ps2fetch and neofetch are unaffected.

Two more details that bite on this kernel:
  - both filesystems are mounted "sync": on 2.4 a dirty page written through
    the loop device into a file on vfat can deadlock
  - the initrd has no "cmp", so TOOLS\boot.sh uses a version marker
    (/etc/ps2tools-N) to decide whether to reinstall the tools

nopivot=1 drops to a shell right before pivot_root
(CONFIG-SHELL-NOPIVOT.TXT is exactly that):
  cat /newroot/etc/fstab
  /bin/busybox ls /newroot/sbin
"exec /sbin/init" then continues a normal boot.