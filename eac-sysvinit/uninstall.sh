#!/bin/sh
# Remove the SysVinit EAC adapter. Epic's own files are left untouched.
set -eu
[ "$(id -u)" -eq 0 ] || { echo "Run this as root." >&2; exit 1; }
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
base=/usr/local/libexec/eac-sysvinit
rc=/etc/rc.d/rc.eac
conf=/etc/default/easyanticheat_eos
if [ -e "$rc" ] && ! grep -q 'SysVinit controller for Epic Easy Anti-Cheat' "$rc"; then
    echo "$rc is not owned by this adapter. Not touching it." >&2
    exit 1
fi
if [ -e "$rc" ]; then
    [ -x "$rc" ] || {
        echo "$rc exists but is not executable; refusing to remove files." >&2
        exit 1
    }
    "$rc" stop || {
        echo "Could not stop EAC adapter; leaving files in place." >&2
        exit 1
    }
    status=0
    "$rc" status >/dev/null 2>&1 || status=$?
    [ "$status" -eq 3 ] || {
        echo "EAC adapter is not confirmed stopped (status $status); leaving files in place." >&2
        exit 1
    }
fi
rm -f "$rc" "$base/eac-activate" "$base/bin/systemctl" "$base/bin/systemd-run"
rm -f /var/lib/eac-sysvinit/enabled
rmdir /var/lib/eac-sysvinit 2>/dev/null || :
if [ -e "$conf" ]; then
    if [ -f "$here/easyanticheat_eos.conf" ] && cmp -s "$conf" "$here/easyanticheat_eos.conf"; then
        rm -f "$conf"
    else
        echo "Kept $conf because it has local changes."
    fi
fi
if [ -L "$base/lib/libsystemd.so.0" ]; then
    target=$(readlink "$base/lib/libsystemd.so.0")
    case "$target" in
        */libelogind.so.0|libsystemd.so.0.46.0) rm -f "$base/lib/libsystemd.so.0" ;;
    esac
fi
# Installed by earlier versions of this adapter.
rm -f "$base/lib/libsystemd.so.0.46.0"
rmdir "$base/bin" 2>/dev/null || :
rmdir "$base/lib" 2>/dev/null || echo "Kept $base/lib because it is not empty."
rmdir "$base" 2>/dev/null || :
echo "eac-sysvinit removed. Log /var/log/easyanticheat_eos.log was kept."
