# 0149. Sway exports DISPLAY to the user session

Date: 2026-12-21
Status: Accepted

## Context

The Corebrum Sway session starts from `/etc/corebrum/sway/config` and does not include Ubuntu's `/etc/sway/config.d/50-systemd-user.conf`. The session imported `WAYLAND_DISPLAY` and related variables into the systemd and D-Bus user environment, and left out `DISPLAY`. Thunar started as a user daemon then had no X11 display. VLC 3 on Ubuntu has the Qt xcb plugin and no Qt Wayland plugin, so opening a video from Thunar aborted. Other D-Bus activated X11 apps had the same gap.

## Decision

- The Sway config imports `DISPLAY` with `WAYLAND_DISPLAY`, `XDG_CURRENT_DESKTOP`, `XDG_SESSION_TYPE`, `SWAYSOCK`, `HOME`, `XDG_RUNTIME_DIR`, `XDG_STATE_HOME`, and `USER`.
- The session still does not include `/etc/sway/config.d/*`. Those snippets can conflict with Corebrum's own settings.
- The desktop profile already installs `xwayland`.

## Consequences

A machine that already installed the desktop needs `sudo corebrum install desktop` and a new login so the user environment picks up `DISPLAY`. After that, a file opened from Thunar can reach XWayland.
