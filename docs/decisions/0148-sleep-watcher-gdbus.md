# 0148. Sleep watcher listens with gdbus on systemd 255

Date: 2026-12-21
Status: Accepted

## Context

Decision 0146 holds a logind delay inhibitor and locks before suspend. The watcher waited with `busctl --system wait` because `busctl monitor` asks for BecomeMonitor, which the desktop session is denied. `busctl wait` arrived in systemd 257. Ubuntu 24.04 ships systemd 255, so that verb fails immediately with `Unknown command verb 'wait'`. The watch loop then restarted `systemd-inhibit` several times a second. On a Jetson Orin Nano Super that cost about 1.2 cores, and `polkitd` memory kept growing. Lock-before-sleep on that path never ran. Ubuntu 26.04 ships systemd 259, where `busctl wait` exists.

## Decision

- The watcher listens with `gdbus monitor --system` on `org.freedesktop.login1` `/org/freedesktop/login1`. That call adds a match rule and does not need BecomeMonitor. The desktop profile installs Ubuntu `libglib2.0-bin`, which provides `gdbus`. Noble publishes 2.80.0 and resolute publishes 2.88.0.
- `PrepareForSleep` true still locks with gtklock before the inhibitor is released. After resume, the watcher waits up to 15 seconds for `PrepareForSleep` false, then takes another inhibitor.
- If the listener exits or the inhibitor cannot start, the watch loop sleeps 5 seconds before trying again. A missing `gdbus` leaves the watcher stopped instead of spinning.
- `busctl get-property` still reads `CanSuspend`. The session still starts `corebrum-sleep watch` at login.

## Consequences

A desktop install that already ran needs `sudo corebrum install desktop` again so the script and `libglib2.0-bin` land, then a new login so the watcher restarts. Ubuntu 24.04 and 26.04 share that listener. Decision 0146 still owns the Sleep switch, lid policy, and T2 resume hook.
