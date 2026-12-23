# eac-sysvinit

SysVinit adapter for Epic's Easy Anti-Cheat (EAC Linux v2), intended for
Slackware-style systems.

This directory is separate from `eac-openrc/`. It does not replace or modify
the OpenRC implementation.

## Design

- `eac-activate` provides the abstract Unix socket and systemd-compatible
  socket handoff/readiness behavior required by Epic's unmodified service.
- `rc.eac` is the SysVinit service control script. It runs the activation
  engine in the background, maintains a PID file, and logs to
  `/var/log/easyanticheat_eos.log`.
- `systemctl` is a narrowly scoped compatibility command for the operations
  Epic's setup program is known to use. It must only be placed in the private
  directory passed to Epic's installer/launcher, never on the system PATH.
- `systemd-run` records and rejects the currently unexplained call, matching
  the conservative behavior of the OpenRC adapter.
- `install.sh` installs files but does not start the adapter, alter the
  bootloader, change Secure Boot keys, or modify `/etc/rc.d/rc.local`.

## Slackware boot integration

Slackware does not provide OpenRC runlevels or a generic service enablement
database. The adapter will therefore keep enablement state separately and
document the exact optional `rc.local` hook. No existing boot script is
silently rewritten.

## Important

This adapter does not bypass EAC checks. It runs Epic's own service and
preserves the socket-activation protocol. The boot-chain portion of this
project is separate and is not changed by this service adapter.

The implementation is not considered ready for real use until its isolated
self-tests pass and it has been reviewed on the target Slackware installation.
