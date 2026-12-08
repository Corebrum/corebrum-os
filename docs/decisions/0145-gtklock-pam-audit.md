# 0145. gtklock build installs libaudit-dev

Date: 2026-12-08
Status: Accepted

## Context

`sudo corebrum install desktop` on Ubuntu 26.04 builds gtklock 4.0.0 after gtk-session-lock. Meson finds `libpam0g-dev` and then stops:

```
Dependency lookup for pam with method 'pkgconfig' failed: Could not generate cflags for pam:
Package 'audit', required by 'pam', not found
```

`libpam0g-dev` 1.7.0-5ubuntu3.2 ships `/usr/lib/x86_64-linux-gnu/pkgconfig/pam.pc` with `Requires.private: audit`. That line is an Ubuntu addition; upstream Linux-PAM 1.7.0 `pam.pc.in` does not list audit. pkgconf 2.5.1 follows `Requires.private` when it emits cflags. `audit.pc` is in `libaudit-dev` and itself has `Requires.private: libcap-ng`. `libaudit-dev` depends on `libcap-ng-dev`, which ships that file. `libpam0g-dev` depends on neither. Ubuntu 24.04's PAM 1.5.3 `pam.pc` does not require audit.

## Decision

- The gtklock source build installs `libaudit-dev` with `libpam0g-dev` on both releases.
- The installer does not set `PKG_CONFIG_PATH` to hide the audit requirement, and it does not patch `pam.pc`.

## Consequences

A desktop install on Ubuntu 26.04 can configure and link gtklock 4. Apt installs `libcap-ng-dev` because `libaudit-dev` depends on it, so Meson can resolve both `audit` and `libcap-ng`. The same package list is used on Ubuntu 24.04, where `pam.pc` does not require audit. An install that already failed at this Meson step succeeds on the next `sudo corebrum install desktop`.
