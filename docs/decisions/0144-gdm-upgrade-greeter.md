# 0144. A gdm3 upgrade keeps the Corebrum greeter

Date: 2026-12-08
Status: Accepted

## Context

On this Ubuntu Desktop machine, `gdm3` upgraded from `50.1-0ubuntu0.1` to `50.3-0ubuntu0.2` at 17:30 on 2026-12-07 while a Corebrum session was already up. The package's configure script rewrites `/etc/systemd/system/display-manager.service` from the daemon named in `/etc/X11/default-display-manager`. That file was still `/usr/sbin/gdm3`, so the upgrade pointed the next boot at GNOME. The running greetd session stayed up until shutdown at 18:48. The next power-on started GNOME Display Manager.

The desktop install already removes a non-greetd `display-manager.service` symlink and enables greetd. It left the X11 selector on GDM, so every later `gdm3` configure takes the alias back. Decision 0096 still describes how the two greeters switch.

## Decision

- When the desktop install enables greetd, and `/usr/sbin/greetd` is present, it writes that path to `/etc/X11/default-display-manager`. The basename is `greetd`, so a later `gdm3` configure refreshes `/etc/systemd/system/display-manager.service` toward `/lib/systemd/system/greetd.service`.
- The previous selector is recorded once in `/etc/corebrum/desktop.state` as `previous_default_display_manager`. A missing file is recorded as `previous_default_display_manager_absent=1`. A selector that already names the greetd binary is left as it is.
- Desktop uninstall restores that recorded selector when it restores the previous greeter symlink. When the symlink is still present, the selector stays. A selector this install created on a machine that had none is removed.
- Switching to the previous desktop writes the recorded selector back. Switching to Corebrum writes `/usr/sbin/greetd` again. The steps are in `docs/installation/desktop.md` and `config/getting-started/desktop.html`.
- A missing greetd binary leaves the selector unchanged.

## Consequences

`sudo corebrum install desktop`, including Super+Space Updates on the Corebrum row, selects greetd again and keeps that selection across a later `gdm3` upgrade. GNOME stays installed. Uninstall and the documented switch back to the Ubuntu or NVIDIA desktop put the previous selector back, so a later `gdm3` upgrade follows that choice. An install from before this decision keeps the old selector until the next desktop install or until the operator writes `/usr/sbin/greetd` to `/etc/X11/default-display-manager`.
