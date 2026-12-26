#!/bin/sh
# Start the Epic Games Launcher for Fortnite. The launcher's AppImage must be
# on the Desktop. Run this as the user who plays, not as root.

fail() {
    echo "$1" >&2
    if command -v kdialog >/dev/null 2>&1; then kdialog --error "$1" 2>/dev/null; fi
    exit 1
}

[ "$(id -u)" -ne 0 ] || fail "Run this as your normal user, not as root."

desktop=$(xdg-user-dir DESKTOP 2>/dev/null)
[ -n "$desktop" ] || desktop=$HOME/Desktop

# The newest version, if there are several
launcher=$(ls "$desktop"/EpicGamesLauncher-x86_64-*.AppImage 2>/dev/null | sort -V | tail -n 1)
[ -n "$launcher" ] || fail "No EpicGamesLauncher-x86_64-*.AppImage in $desktop. Get it from https://launcher.epicgames.com"
[ -x "$launcher" ] || chmod +x "$launcher"

# With two graphics cards, run the game on the NVIDIA one
if [ -r /proc/driver/nvidia/version ]; then
    export __NV_PRIME_RENDER_OFFLOAD=1
    export __VK_LAYER_NV_optimus=NVIDIA_only
    export DXVK_FILTER_DEVICE_NAME=NVIDIA
    export VKD3D_FILTER_DEVICE_NAME=NVIDIA
fi

export LD_LIBRARY_PATH=/usr/local/libexec/eac-sysvinit/lib
exec "$launcher"
