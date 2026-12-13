#!/bin/sh
# Persistent root init, shell mode.
# Runs under BusyBox v0.60.5 msh: no functions, { }, elif, $(( )) or ${x%y}.
# Params: cdrom= newroot= autostart= nopivot=1
PATH="/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"
cdrom=${cdrom:-/dev/sda1}
newroot=${newroot:-/cdrom/PS2NS/DISC.BIN}
autostart=${autostart:-4}
echo "initrd[0]: init parsed and running"

if [ "$autostart" = n ]; then echo "Press return to continue."; read
else echo "Boot continues in $autostart seconds..."; sleep $autostart; fi

mount -t proc proc /proc || /bin/sh
echo "initrd[1]: proc mounted"

echo "initrd[2]: mounting $cdrom rw on /cdrom"
# sync on both mounts: on 2.4 a dirty page written through the loop device into
# a file on vfat can deadlock
mount -t vfat -o rw,sync "$cdrom" /cdrom 2>/tmp/e || mount -t vfat -o rw "$cdrom" /cdrom 2>/tmp/e || mount "$cdrom" /cdrom || /bin/sh
echo "initrd[3]: /cdrom mounted"

echo "initrd[4]: FAT write test 4 KiB on /cdrom"
if /bin/busybox dd if=/dev/zero of=/cdrom/.wtest bs=1024 count=4 2>/tmp/e; then echo "initrd[5]: FAT write ok"
else echo "initrd[5]: FAT WRITE FAILED"; cat /tmp/e; fi
/bin/busybox sync
rm -f /cdrom/.wtest
echo "initrd[6]: FAT test cleaned up"

echo "initrd[7]: mounting root image rw (sync)"
RW=0
if mount -t ext2 -o loop,rw,sync "$newroot" /newroot 2>/tmp/e; then RW=1
else
  echo "initrd[8]: rw mount failed:"; cat /tmp/e
  echo "initrd[8]: clearing ext2 dirty flag and retrying"
  # byte 1082 is the ext2 s_state field: 0x0001 = cleanly unmounted
  printf '\001\000' | /bin/busybox dd of="$newroot" bs=1 seek=1082 count=2 conv=notrunc 2>/dev/null  if mount -t ext2 -o loop,rw,sync "$newroot" /newroot 2>/tmp/e; then RW=1
  else echo "initrd[8]: retry failed:"; cat /tmp/e; fi
fi
if [ "$RW" = 1 ]; then echo "initrd[9]: root image is mounted"; else echo "initrd[9]: root image NOT mounted"; fi

if [ "$RW" = 1 ]; then
  echo "ROOT is READ-WRITE - changes will be kept."
  echo "initrd[10]: write test 64 KiB through loop"
  if /bin/busybox dd if=/dev/zero of=/newroot/.wtest bs=1024 count=64 2>/tmp/e; then echo "initrd[11]: 64 KiB written"
  else echo "initrd[11]: WRITE TEST FAILED"; cat /tmp/e; fi
  /bin/busybox sync
  rm -f /newroot/.wtest
  echo "initrd[12]: test file removed and synced"

  if [ -f /cdrom/PS2NS/TOOLS/init-config.sh ]; then
    echo "initrd[13]: running PS2NS/TOOLS/init-config.sh"
    sh /cdrom/PS2NS/TOOLS/init-config.sh /newroot /etc/shellonly
    echo "initrd[14]: init-config.sh returned"
  else
    echo "initrd[13]: PS2NS/TOOLS/init-config.sh NOT FOUND"
  fi
  /bin/busybox sync
  echo "initrd[15]: synced"

  if [ -f /cdrom/PS2NS/TOOLS/boot.sh ]; then
    echo "initrd[16]: installing tools"
    sh /cdrom/PS2NS/TOOLS/boot.sh /newroot
    echo "initrd[17]: tools step done"
  else
    echo "initrd[16]: PS2NS/TOOLS/boot.sh NOT FOUND"
  fi
else
  echo "ROOT is READ-ONLY - writable mount failed."
  mount -t ext2 -o loop,ro "$newroot" /newroot || /bin/sh
fi

if [ -n "$nopivot" ]; then echo "initrd[X]: nopivot set - shell here"; /bin/sh; fi

if [ -d /newroot/oldroot ]; then echo "initrd[18]: /newroot/oldroot present"
else echo "initrd[18]: /newroot/oldroot MISSING - shell"; /bin/sh; fi

echo "initrd[19]: pivot_root /newroot /newroot/oldroot"
pivot_root /newroot /newroot/oldroot || /bin/sh
umount /oldroot/proc 2>/dev/null
mount -t proc proc /proc || /bin/sh
echo "initrd[20]: exec /sbin/init"
exec /sbin/init
