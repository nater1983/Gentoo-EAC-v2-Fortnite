# eac-sysvinit

SysVinit adapter for Epic's Easy Anti-Cheat (EAC Linux v2), intended for
Slackware-style systems.

This directory is separate from `eac-openrc/`. It does not replace or modify
the OpenRC implementation.

## Files

- `eac-activate`: provides the abstract Unix socket, systemd-compatible
  socket handoff, and readiness notification behavior required by Epic's
  unmodified service.
- `rc.eac`: SysVinit service controller with a PID file and log.
- `systemctl`, `systemd-run`: private compatibility commands for Epic's
  setup program. They must never be installed on the system PATH.
- `easyanticheat_eos.conf`: defaults installed as
  `/etc/default/easyanticheat_eos`.
- `install.sh`, `uninstall.sh`: install and remove the adapter.

## Install and start

Run the installer as root:

```sh
su -
cd /path/to/Gentoo-EAC-v2-Fortnite/eac-sysvinit
sh ./install.sh
```

The installer does not start the adapter, enable it at boot, modify
`rc.local`, alter the bootloader, or change Secure Boot keys.

Start and inspect it manually:

```sh
/etc/rc.d/rc.eac start
/etc/rc.d/rc.eac status
/usr/local/libexec/eac-sysvinit/eac-activate --check
```

The log is `/var/log/easyanticheat_eos.log`.

When invoking Epic's setup program, expose the compatibility commands and
private library only to that invocation. For example, adapt the final command
to the install/update operation you are performing:

```sh
PATH=/usr/local/libexec/eac-sysvinit/bin:$PATH \
LD_LIBRARY_PATH=/usr/local/libexec/eac-sysvinit/lib \
/usr/local/bin/easyanticheat_eos --help
```

Do not copy the shim to `/usr/bin/systemctl` or otherwise add it to the
normal PATH. The exact setup invocation should follow Epic's instructions;
the example above only shows the environment needed by the adapter.

## Enable at boot on Slackware

SysVinit does not have OpenRC runlevels or an equivalent standard enablement
database. Epic's `systemctl enable` compatibility call records an enabled
marker under `/var/lib/eac-sysvinit/`, but it does not rewrite your startup
scripts.

After reviewing the change, add this guarded line to
`/etc/rc.d/rc.local` if you want the adapter to start automatically:

```sh
[ ! -x /etc/rc.d/rc.eac ] || [ ! -f /var/lib/eac-sysvinit/enabled ] || /etc/rc.d/rc.eac start
```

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

## Library compatibility

Epic's binaries request `libsystemd.so.0`. The installer first checks for a
system-provided library. If absent, it looks for elogind and checks for the
required `sd_listen_fds`, `sd_notify`, and `sd_is_socket` symbols before
creating a private link in the adapter directory. It never creates a global
`libsystemd.so.0` link.

Symbol presence alone is not the final ABI check. Verify symbol versions and
run Epic's installation verification on the target Slackware system before
treating the library arrangement as validated.

## Scope and safety

This adapter does not bypass EAC checks. It runs Epic's own service and
preserves the socket-activation protocol. The boot-chain portion of this
project is separate and is not changed by this service adapter.

The implementation is not considered ready for real use until its isolated
tests pass and it has been reviewed on the target Slackware installation.
