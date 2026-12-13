#!/bin/sh
# Installs the tools into /usr/local/bin: sh boot.sh /newroot
# Runs under BusyBox v0.60.5 msh, which has no loops worth trusting, so each
# tool is listed out. No cmp applet either: bump V to reinstall everything.

r="$1"
if [ -z "$r" ]; then r=/newroot; fi
d=/cdrom/PS2NS/TOOLS
V=5
mark="$r/etc/ps2tools-$V"

if [ -f "$mark" ]; then echo "tools: already installed (v$V)"; exit 0; fi

mkdir -p "$r/usr/local/bin"

if [ -f "$d/ps2fetch" ]; then
  if cp "$d/ps2fetch" "$r/usr/local/bin/ps2fetch" 2>/dev/null; then
    chmod 755 "$r/usr/local/bin/ps2fetch" 2>/dev/null
    echo "tools: installed ps2fetch"
  else
    echo "tools: FAILED to copy ps2fetch"
  fi
else
  echo "tools: ps2fetch missing on the stick"
fi

if [ -f "$d/neofetch" ]; then
  if cp "$d/neofetch" "$r/usr/local/bin/neofetch" 2>/dev/null; then
    chmod 755 "$r/usr/local/bin/neofetch" 2>/dev/null
    echo "tools: installed neofetch"
  else
    echo "tools: FAILED to copy neofetch"
  fi
else
  echo "tools: neofetch missing on the stick"
fi

# pfetch is no longer shipped; drop the copy older boots may have installed.
if [ -f "$r/usr/local/bin/pfetch" ]; then
  rm -f "$r/usr/local/bin/pfetch" 2>/dev/null
  echo "tools: removed the old pfetch"
fi

if [ -d "$r/etc" ]; then
  : > "$mark"
  echo "tools: done (v$V)"
else
  echo "tools: $r/etc missing, marker not written"
fi
exit 0
