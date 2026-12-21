# 0151. Waybar can use a per-user config

Date: 2026-12-21
Status: Accepted

## Context

The session started Waybar with `--config /etc/corebrum/waybar/config.json` and the matching system style. Adding a button needed sudo. A Corebrum update recopied those system files, after backing up the previous copies under `/var/log/corebrum/backups/`, and removed buttons the operator had added there. Waybar's reload signal did not pick up the replaced files.

## Decision

- The session and the services refresh start `/usr/local/bin/corebrum-waybar`.
- If `${XDG_CONFIG_HOME:-~/.config}/waybar/config.json` exists, Waybar uses that file. Otherwise it uses `config` in that directory when present. Otherwise it uses `/etc/corebrum/waybar/config.json`.
- If `${XDG_CONFIG_HOME:-~/.config}/waybar/style.css` exists, Waybar uses that file. Otherwise it uses `/etc/corebrum/waybar/style.css`.
- A Corebrum update still replaces only the system copies. It does not write `~/.config/waybar`.

## Consequences

An operator copies the system config and style into `~/.config/waybar/`, edits those copies, and restarts Waybar or logs in again. Later Corebrum updates leave that user copy in place. A machine that already installed the desktop needs the launcher copied and a new login.
