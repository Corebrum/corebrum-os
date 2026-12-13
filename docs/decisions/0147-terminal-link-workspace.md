# 0147. Terminal links open on the current workspace

Date: 2026-12-13
Status: Accepted

## Context

Kitty opens a clicked link with `xdg-open`. Firefox and Chromium keep a single process, and that process opens the URL in an existing window. The window is often on another Sway workspace, so the page shows up there while the terminal stays where the link was clicked.

## Decision

- Kitty's `open_url_with` is `/usr/local/bin/corebrum-open-url`.
- The helper reads the Sway tree. A Firefox or Chromium window already on the focused workspace is focused, and the URL opens as a tab in that window. The snap Firefox window is `app_id=firefox_firefox`.
- When the focused workspace has no browser window, the helper starts `firefox --new-window` or `chromium --new-window` with the URL. Sway places that window on the focused workspace. One of those browsers already running on another workspace is the one that opens. When both are running elsewhere, or neither is running, the desktop default for `https` is used. Firefox is the fallback.
- Super+Shift+Return still runs `firefox` with no address. Menu rows that run `firefox` with an address are unchanged.

## Consequences

`sudo corebrum install desktop` copies the helper and the Kitty config. Super+Space Updates on the Corebrum row fast-forwards this checkout and runs that same install. A terminal that is already open keeps the previous opener until it starts again. A program that calls `xdg-open` itself still follows the desktop handler.
