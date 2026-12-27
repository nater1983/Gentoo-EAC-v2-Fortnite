# eac-sysvinit

SysVinit adapter for Epic's Easy Anti-Cheat (EAC Linux v2), intended for
Slackware-style systems.

This directory is separate from `eac-openrc/`. It does not replace or modify
the OpenRC implementation.

## Files

- `eac-activate`: provides the abstract Unix socket, systemd-compatible
  socket handoff, and readiness notification behavior required by Epic's
  unmodified service.
- `rc.eac`: SysVinit service controller with a PID file and log. `start` also
  sets up what the game needs from the system, see "Enable at boot".
- `systemctl`, `systemd-run`: private compatibility commands for Epic's
  setup program. They must never be installed on the system PATH.
- `easyanticheat_eos.conf`: defaults installed as
  `/etc/default/easyanticheat_eos`.
- `install.sh`, `uninstall.sh`: install and remove the adapter.

## Install

All commands are run as root from the folder that contains this README, unless
stated otherwise.

1. Install the adapter. It starts nothing, does not change `rc.local`, the boot
   loader or the Secure Boot keys.

   ```sh
   sh ./install.sh
   ```

2. Mark it as enabled and start it. Epic's program can ask whether the service
   is enabled, and an install does not set this mark by itself.

   ```sh
   mkdir -p /var/lib/eac-sysvinit
   touch /var/lib/eac-sysvinit/enabled
   /etc/rc.d/rc.eac start
   /etc/rc.d/rc.eac status
   ```

3. Download Epic's setup program. The link is the one on Epic's setup guide:

   ```sh
   curl -fL -o easyanticheat_eos_setup https://modules-cdn.eac-prod.on.epicgames.com/service/linux_x64/easyanticheat_eos_setup
   chmod +x easyanticheat_eos_setup
   ```

4. Run it. The two settings in front apply to this one command: where the
   `systemctl` stand-in is, and where the library is. Replace `USERNAME` with the
   user who plays. Epic's program finds the user by itself only when it is
   started through `sudo` or `pkexec`; from a root shell it needs `--uid`.

   ```sh
   env PATH=/usr/local/libexec/eac-sysvinit/bin:$PATH \
       LD_LIBRARY_PATH=/usr/local/libexec/eac-sysvinit/lib \
       ./easyanticheat_eos_setup install standalone --uid=$(id -u USERNAME)
   ```

5. Compare the adapter with the unit files that Epic's program installed:

   ```sh
   /usr/local/libexec/eac-sysvinit/eac-activate --check
   ```

6. As the user who plays, ask Epic's program if everything is in place. It should
   print `exit code: 0`.

   ```sh
   env PATH=/usr/local/libexec/eac-sysvinit/bin:$PATH \
       LD_LIBRARY_PATH=/usr/local/libexec/eac-sysvinit/lib \
       ./easyanticheat_eos_setup verify-installation standalone; echo "exit code: $?"
   ```

The log is `/var/log/easyanticheat_eos.log`. The commands Epic's program gave to
the `systemctl` stand-in are in the system log under `eac-sysvinit-systemctl`.

Do not copy the stand-in to `/usr/bin/systemctl` or otherwise add it to the
normal PATH.

## Enable at boot on Slackware

SysVinit does not have OpenRC runlevels or an equivalent standard enablement
database. Epic's `systemctl enable` compatibility call records an enabled
marker under `/var/lib/eac-sysvinit/`, but it does not rewrite your startup
scripts.

After reviewing the change, add this to
`/etc/rc.d/rc.local` if you want the adapter to start automatically. It runs
only on the EAC kernel:

```sh
case "$(uname -r)" in
  *-cachyos-eac)
    [ ! -x /etc/rc.d/rc.eac ] || [ ! -f /var/lib/eac-sysvinit/enabled ] || /etc/rc.d/rc.eac start
    ;;
esac
```

`rc.eac start` first does three things that Slackware does not do at boot. If
one of them fails it says so and starts the service anyway:

- mounts `securityfs`
- loads `nvidia-uvm` if the NVIDIA driver is installed. The game needs it for
  DirectX 12.
- raises `vm.max_map_count` to the 1048576 that Proton asks for, if it is
  lower. With the kernel's default, 65530, the game closed on the way back to
  the lobby.

To update an installed adapter, stop it first with `/etc/rc.d/rc.eac stop`,
then run `install.sh` again and start it.

To record enablement without editing `rc.local`, run the Epic setup command
that invokes `systemctl enable`; or create the marker explicitly:

```sh
mkdir -p /var/lib/eac-sysvinit
touch /var/lib/eac-sysvinit/enabled
```

Disable by removing the marker and stopping the service:

```sh
/etc/rc.d/rc.eac stop
rm -f /var/lib/eac-sysvinit/enabled
```

Remove the adapter with `sh ./uninstall.sh` from this directory. It leaves
Epic's installed files and the service log alone.

## Library

Epic's programs need `libsystemd.so.0`, of which they use `sd_listen_fds`,
`sd_notify` and a socket check. Slackware's elogind library provides them under
the same version tags, so `install.sh` links
`/usr/local/libexec/eac-sysvinit/lib/libsystemd.so.0` to
`/lib64/libelogind.so.0`. Only Epic's programs use that folder. Never create a
global `libsystemd.so.0` link.

## Scope and safety

This adapter does not bypass EAC checks. It runs Epic's own service and
preserves the socket-activation protocol. The boot-chain portion of this
project is separate and is not changed by this service adapter.

The implementation is not considered ready for real use until its isolated
tests pass and it has been reviewed on the target Slackware installation.
