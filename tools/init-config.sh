#!/bin/sh
# Writes the runtime config into the writable root:
#   sh init-config.sh /newroot [winns|/etc/shellonly]
# Runs under BusyBox v0.60.5 msh: no functions, { }, elif, $(( )) or ${x%y}.

r="$1"
L="$2"
if [ -z "$r" ]; then r=/newroot; fi
if [ -z "$L" ]; then L=winns; fi
echo "cfg[1]: root=$r login=$L"

if [ -d "$r/etc" ]; then echo "cfg[2]: etc directory ok"
else echo "cfg[2]: $r/etc MISSING - wrong image?"; exit 1; fi

echo "cfg[3]: fastboot flag and tmp directories"
: > "$r/fastboot"
mkdir -p "$r/tmp"
mkdir -p "$r/var/tmp"
chmod 1777 "$r/tmp" 2>/dev/null
chmod 1777 "$r/var/tmp" 2>/dev/null

echo "cfg[4]: writing /etc/fstab"
: > "$r/etc/fstab"
echo "/dev/root    /             ext2    rw,defaults,noatime 0 0" >> "$r/etc/fstab"
echo "/dev/hda1    none          swap    sw                 0 0" >> "$r/etc/fstab"
echo "/dev/ps2mc00 /mnt/mc00     ps2mcfs user,noauto        0 0" >> "$r/etc/fstab"
echo "/dev/ps2mc10 /mnt/mc10     ps2mcfs user,noauto        0 0" >> "$r/etc/fstab"
echo "/dev/sda1    /mnt/sda1     vfat    user,noauto        0 0" >> "$r/etc/fstab"
echo "none         /proc         proc    defaults           0 0" >> "$r/etc/fstab"
echo "none         /proc/bus/usb usbdevfs defaults          0 0" >> "$r/etc/fstab"
echo "cfg[5]: fstab written"

echo "cfg[6]: liveconfig and xmode"
echo "LOGINSCRIPT=$L" > "$r/etc/liveconfig"
: > "$r/etc/xmode"

echo "cfg[7]: login script /etc/shellonly"
: > "$r/etc/shellonly"
echo "" >> "$r/etc/shellonly"
echo "echo '=== PS2 Linux - shell mode ==='" >> "$r/etc/shellonly"
echo "echo '  winns                 start NetSurf browser'" >> "$r/etc/shellonly"
echo "echo '  ps2fetch              system summary'" >> "$r/etc/shellonly"
echo "echo '  free / df -h /        memory and free space'" >> "$r/etc/shellonly"
echo "echo '  sudo poweroff         clean shutdown'" >> "$r/etc/shellonly"
echo "echo ''" >> "$r/etc/shellonly"

echo "cfg[8]: disabling network/NFS/modutils boot services"
cd "$r/etc/rcS.d" 2>/dev/null
[ -e S39ifupdown ] && mv S39ifupdown off-S39ifupdown
[ -e S40networking ] && mv S40networking off-S40networking
[ -e S41dhcp-client ] && mv S41dhcp-client off-S41dhcp-client
[ -e S41portmap ] && mv S41portmap off-S41portmap
[ -e S45mountnfs.sh ] && mv S45mountnfs.sh off-S45mountnfs.sh
[ -e S20modutils ] && mv S20modutils off-S20modutils
[ -e S20module-init-tools ] && mv S20module-init-tools off-S20module-init-tools
[ -e S55depmod ] && mv S55depmod off-S55depmod
[ -e S30checkroot.sh ] && mv S30checkroot.sh off-S30checkroot.sh
cd "$r/etc/rc2.d" 2>/dev/null
[ -e S19nfs-common ] && mv S19nfs-common off-S19nfs-common
[ -e S20nfs-kernel-server ] && mv S20nfs-kernel-server off-S20nfs-kernel-server
[ -e S20inetd ] && mv S20inetd off-S20inetd
[ -e S20ssh ] && mv S20ssh off-S20ssh
[ -e S20lpd ] && mv S20lpd off-S20lpd
[ -e S20exim ] && mv S20exim off-S20exim
[ -e S22ntpdate ] && mv S22ntpdate off-S22ntpdate
[ -e S23ntp ] && mv S23ntp off-S23ntp
[ -e S91apache ] && mv S91apache off-S91apache
cd /
echo "cfg[9]: services disabled"

/bin/busybox sync
echo "cfg[10]: sync done - config complete"
exit 0
