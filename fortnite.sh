#!/bin/sh
# Start the Epic Games Launcher for Fortnite. The launcher's AppImage is kept
# on the Desktop and downloaded if missing. Run this as the user who plays,
# not as root.

URL=https://launcher-public-service-prod06.ol.epicgames.com/launcher/api/installer/download/EpicGamesLauncher-x86_64.AppImage

fail() {
    echo "$1" >&2
    if command -v kdialog >/dev/null 2>&1; then kdialog --error "$1" 2>/dev/null; fi
    exit 1
}

[ "$(id -u)" -ne 0 ] || fail "Run this as your normal user, not as root."

desktop=$(xdg-user-dir DESKTOP 2>/dev/null)
[ -n "$desktop" ] || desktop=$HOME/Desktop

# The newest version, if there are several
launcher=$(ls "$desktop"/EpicGamesLauncher-x86_64*.AppImage 2>/dev/null | sort -V | tail -n 1)
if [ -z "$launcher" ]; then
    launcher=$desktop/EpicGamesLauncher-x86_64.AppImage
    mkdir -p "$desktop"
    curl -fL -o "$launcher.part" "$URL" && mv "$launcher.part" "$launcher" || {
        rm -f "$launcher.part"
        fail "Could not download the launcher from $URL"
    }
fi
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
