# 0152. Workspaces switch every screen together

Date: 2026-12-26
Status: Accepted

## Context

Sway shows one workspace on each output. A laptop on workspace 2 and an external monitor on workspace 3 kept the browser on the external screen when the operator pressed Super+1 or Super+2. The operator wanted one workspace to use both screens: different apps or browser windows on each monitor, and Super+1 through Super+5 to change that whole desk.

Sway cannot show the same workspace on two outputs. The bar already lists 1 through 5 on every screen, which made the independent switch look like a fault.

## Decision

- `/usr/local/bin/corebrum-workspace` keeps logical workspaces 1 through 5 in step. The laptop panel, or the leftmost output when no `eDP` panel is present, uses workspaces 1 through 5. The next output uses 11 through 15. A third output uses 21 through 25.
- Super+1 through Super+5 run `corebrum-workspace switch`. Super+Shift+1 through Super+Shift+5 run `corebrum-workspace move`, which keeps the window on the same screen.
- The session starts `corebrum-workspace watch`. A bar click or a hotplug rehomes windows onto the pair for that screen and switches the other screens to the same logical workspace.
- Waybar shows workspaces for that output only. `format-icons` draws 11 through 15 and 21 through 25 as 1 through 5. `/usr/local/bin/corebrum-waybar` pins empty workspaces 1 through 5 to the laptop panel and 11 through 15 to the next output, so the external bar does not also list the laptop names.
- The workspace showing on each screen is teal. Sway marks only one workspace focused, so the bar also highlights the visible workspace on the other screen.
- One screen keeps workspaces 1 through 5.

## Consequences

A desktop install copies the helper, the Sway binds, and the Waybar config. The running session keeps the previous binds until Sway reloads that config. Switching workspaces focuses each output in turn, then restores the screen that was focused, so the pointer can move. An independent per-screen workspace mode is not part of this change.
