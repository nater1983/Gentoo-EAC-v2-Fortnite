#!/bin/sh
# Install the Slackware SysVinit EAC adapter. Run as root.
set -eu
[ "$(id -u)" -eq 0 ] || { echo "Run this as root." >&2; exit 1; }
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
base=/usr/local/libexec/eac-sysvinit
rc=/etc/rc.d/rc.eac
conf=/etc/default/easyanticheat_eos
for file in eac-activate rc.eac systemctl systemd-run easyanticheat_eos.conf; do
    [ -f "$here/$file" ] || { echo "Missing $here/$file" >&2; exit 1; }
done
# Epic's programs ask for libsystemd.so.0. Slackware's elogind library has the
# functions they use, under the same version tags.
elogind=/lib64/libelogind.so.0
old_lib=$base/lib/libsystemd.so.0.46.0
soname_lib=$base/lib/libsystemd.so.0
[ -e "$elogind" ] || { echo "Missing $elogind (package elogind)." >&2; exit 1; }

if [ -e "$rc" ] && ! grep -q 'SysVinit controller for Epic Easy Anti-Cheat' "$rc"; then
    echo "$rc exists and is not this adapter. Not replacing it." >&2
    exit 1
fi
if [ -e "$rc" ]; then
    [ -x "$rc" ] || {
        echo "$rc exists but is not executable; refusing to upgrade." >&2
        exit 1
    }
    status=0
    "$rc" status >/dev/null 2>&1 || status=$?
    case "$status" in
        3) ;;
        0)
            echo "EAC adapter is running. Stop it before installing or upgrading." >&2
            exit 1
            ;;
        *)
            echo "Could not establish EAC adapter status (exit $status); refusing to upgrade." >&2
            exit 1
            ;;
    esac
fi
install -d -o root -g root -m 0755 "$base" "$base/bin" "$base/lib" /etc/default
install -o root -g root -m 0755 "$here/eac-activate" "$base/eac-activate"
install -o root -g root -m 0755 "$here/systemctl" "$base/bin/systemctl"
install -o root -g root -m 0755 "$here/systemd-run" "$base/bin/systemd-run"
install -o root -g root -m 0755 "$here/rc.eac" "$rc"
if [ -e "$conf" ]; then
    echo "Kept existing $conf"
else
    install -o root -g root -m 0644 "$here/easyanticheat_eos.conf" "$conf"
fi
# Private link, used for Epic's programs only.
# The old_lib file was installed by earlier versions of this adapter.
rm -f "$old_lib"
ln -sfn "$elogind" "$soname_lib"
cat <<EOF
Installed:
  $base/eac-activate
  $base/bin/systemctl and $base/bin/systemd-run (private; not on normal PATH)
  $soname_lib -> $elogind
  $rc
  $conf
Nothing was started or enabled.
To start now: $rc start
To enable at boot on the EAC kernel, add this to /etc/rc.d/rc.local:
  case "\$(uname -r)" in
    *-cachyos-eac)
      grep -q securityfs /proc/mounts || mount -t securityfs securityfs /sys/kernel/security
      [ ! -x /usr/bin/nvidia-modprobe ] || /usr/bin/nvidia-modprobe -u -c=0
      [ "\$(cat /proc/sys/vm/max_map_count)" -ge 1048576 ] || echo 1048576 > /proc/sys/vm/max_map_count
      [ ! -x $rc ] || [ ! -f /var/lib/eac-sysvinit/enabled ] || $rc start
      ;;
  esac
EOF
