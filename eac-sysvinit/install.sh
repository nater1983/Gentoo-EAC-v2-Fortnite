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
# Do not substitute elogind for libsystemd automatically. A few matching
# sd_* symbols do not establish ABI compatibility with Epic's actual binary.
if ldconfig -p 2>/dev/null | grep -q 'libsystemd\.so\.0'; then
    echo "System libsystemd.so.0 found."
elif [ -e "$base/lib/libsystemd.so.0" ]; then
    echo "Warning: existing private $base/lib/libsystemd.so.0 was preserved."
    echo "Its compatibility with Epic's service has not been verified." >&2
else
    echo "No libsystemd.so.0 found; no elogind compatibility link was created."
    echo "Inspect Epic's actual binary before selecting a compatibility library." >&2
fi
cat <<EOF
Installed:
  $base/eac-activate
  $base/bin/systemctl and $base/bin/systemd-run (private; not on normal PATH)
  $rc
  $conf
Nothing was started or enabled.
To start now: $rc start
To enable at boot, add this guarded line to /etc/rc.d/rc.local:
  [ ! -x $rc ] || [ ! -f /var/lib/eac-sysvinit/enabled ] || $rc start
EOF
