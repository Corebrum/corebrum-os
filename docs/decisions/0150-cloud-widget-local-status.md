# 0150. Waybar Cloud reads local Synapse state

Date: 2026-12-21
Status: Accepted

## Context

Waybar `custom/cloud` ran `corebrum-synapse-status` every 5 seconds. That helper called `/usr/local/bin/synapse status --json`. The Synapse wrapper sources ROS and starts Node on every call. On a Jetson Orin Nano Super each poll took about 5.7 seconds and 3.3 seconds of CPU, and a 5 second interval let calls overlap. Those short-lived processes also joined the Zenoh graph.

`synapse status --json` itself only reads pidfiles, `pgrep`, and the OpenClaw user unit. The bar does not need a ROS session to color the Cloud chip.

## Decision

- `corebrum-synapse-status` builds the same status object from `/tmp/synapse-*.pid`, the same `pgrep` patterns as the CLI, and `systemctl --user is-active openclaw-gateway.service` with a 2 second timeout. It does not run `synapse status --json` and does not source ROS.
- Waybar polls that helper every 30 seconds. A second poll that starts while the first is still running prints the last cached chip instead of starting another check.
- Clicking Cloud still opens the Super+Space Cloud menu. Interactive `synapse status` is unchanged.

## Consequences

A desktop install that already ran needs the status helper and Waybar config copied again, then Waybar restarted or a new login. The Cloud chip can lag by up to 30 seconds. Decision 0118 still owns the click path.
