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
# Validate bundled and pre-existing private libraries before installation.
bundled_lib=$here/libsystemd.so.0.46.0
versioned_lib=$base/lib/libsystemd.so.0.46.0
soname_lib=$base/lib/libsystemd.so.0

validate_library() {
    file=$1
    description=$2

    [ -f "$file" ] || {
        echo "$description is missing or is not a regular file: $file" >&2
        return 1
    }
    readelf -h "$file" 2>/dev/null |
        grep -q 'Machine:.*Advanced Micro Devices X86-64' || {
        echo "$description is not an x86-64 ELF library: $file" >&2
        return 1
    }
    readelf -d "$file" 2>/dev/null |
        grep -Fq 'Library soname: [libsystemd.so.0]' || {
        echo "$description has an unexpected SONAME: $file" >&2
        return 1
    }
}

if [ -f "$bundled_lib" ] || [ -e "$bundled_lib" ] || [ -L "$bundled_lib" ]; then
    command -v readelf >/dev/null 2>&1 || {
        echo "readelf is required to validate libsystemd.so.0." >&2
        exit 1
    }
    validate_library "$bundled_lib" "Bundled libsystemd.so.0.46.0" || exit 1
fi

for private_lib in "$versioned_lib" "$soname_lib"; do
    if [ -e "$private_lib" ] || [ -L "$private_lib" ]; then
        command -v readelf >/dev/null 2>&1 || {
            echo "readelf is required to validate private libraries." >&2
            exit 1
        }
        validate_library "$private_lib" "Existing private library" || exit 1
    fi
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
# Install the optional genuine systemd library privately.
if [ -f "$bundled_lib" ]; then
    if [ -e "$versioned_lib" ] || [ -L "$versioned_lib" ]; then
        echo "Kept existing validated private $versioned_lib"
    else
        install -o root -g root -m 0755 "$bundled_lib" "$versioned_lib"
    fi

    if [ -e "$soname_lib" ] || [ -L "$soname_lib" ]; then
        echo "Kept existing validated private $soname_lib"
    else
        ln -s libsystemd.so.0.46.0 "$soname_lib"
    fi

    echo "Private libsystemd.so.0 installed or preserved."
    echo "Compatibility with Epic's actual service remains to be verified."
elif [ -e "$soname_lib" ] || [ -L "$soname_lib" ]; then
    echo "Existing validated private libsystemd.so.0 preserved."
elif ldconfig -p 2>/dev/null | grep -q 'libsystemd\.so\.0'; then
    echo "System libsystemd.so.0 found; no private copy installed."
else
    echo "No libsystemd.so.0 supplied or found."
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
