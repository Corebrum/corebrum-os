#!/usr/bin/env bash
# Open a URL on the focused Sway workspace.
# Kitty calls this when a link is clicked. A Firefox or Chromium window
# already on this workspace gets a new tab. Otherwise a new window opens
# here, including when that browser is open on another workspace.
set -euo pipefail

# corebrum_open_url_plan <default>
# default is firefox or chromium. The Sway tree is JSON on stdin.
# Prints "tab <con_id> <browser>" or "window <browser>".
corebrum_open_url_plan() {
  local default="$1"
  python3 -c "$(cat <<'PY'
import json
import sys

default = sys.argv[1]
tree = json.load(sys.stdin)

families = {
    "firefox": {"firefox", "firefox_firefox", "org.mozilla.firefox"},
    "chromium": {
        "chromium",
        "chromium_chromium",
        "chromium-browser",
        "google-chrome",
        "chrome",
        "org.chromium.chromium",
    },
}

def family_of(node):
    app = (node.get("app_id") or "").lower()
    props = node.get("window_properties") or {}
    cls = (props.get("class") or "").lower()
    for name, ids in families.items():
        if app in ids or cls in ids:
            return name
    return None

def has_browser_child(node):
    for key in ("nodes", "floating_nodes"):
        for child in node.get(key) or []:
            if family_of(child) or has_browser_child(child):
                return True
    return False

state = {"focused_ws": None, "windows": []}

def walk(node, workspace):
    if node.get("type") == "workspace":
        workspace = node.get("name") or ""
    if node.get("focused") and workspace and workspace != "__i3_scratch":
        state["focused_ws"] = workspace
    fam = family_of(node)
    ident = node.get("id")
    if fam and isinstance(ident, int) and not has_browser_child(node):
        state["windows"].append(
            {
                "id": ident,
                "family": fam,
                "workspace": workspace,
                "focused": bool(node.get("focused")),
            }
        )
    for key in ("nodes", "floating_nodes"):
        for child in node.get(key) or []:
            walk(child, workspace)

walk(tree, None)
focused = state["focused_ws"]
local = [
    window
    for window in state["windows"]
    if window["workspace"] == focused and focused
]
others = [
    window
    for window in state["windows"]
    if window not in local and window["workspace"] and window["workspace"] != "__i3_scratch"
]

def pick(candidates):
    for window in candidates:
        if window["focused"]:
            return window
    for name in ("firefox", "chromium"):
        for window in candidates:
            if window["family"] == name:
                return window
    return candidates[0]

if local:
    chosen = pick(local)
    print("tab %s %s" % (chosen["id"], chosen["family"]))
    raise SystemExit(0)

names = []
for window in others:
    if window["family"] not in names:
        names.append(window["family"])
if len(names) == 1:
    family = names[0]
elif default in names:
    family = default
elif "firefox" in names:
    family = "firefox"
elif names:
    family = names[0]
elif default in ("firefox", "chromium"):
    family = default
else:
    family = "firefox"
print("window %s" % family)
PY
)" "$default"
}

corebrum_open_url_default() {
  local desktop
  desktop="$(xdg-mime query default x-scheme-handler/https 2>/dev/null || true)"
  case "$desktop" in
    firefox*|Firefox*)
      printf '%s\n' firefox
      ;;
    chromium*|google-chrome*|chrome*|Chromium*)
      printf '%s\n' chromium
      ;;
    *)
      if command -v firefox >/dev/null 2>&1; then
        printf '%s\n' firefox
      elif [[ -x /snap/bin/chromium ]] || command -v chromium >/dev/null 2>&1; then
        printf '%s\n' chromium
      else
        printf '%s\n' firefox
      fi
      ;;
  esac
}

corebrum_open_url_bin() {
  case "$1" in
    firefox)
      if command -v firefox >/dev/null 2>&1; then
        command -v firefox
        return 0
      fi
      ;;
    chromium)
      if [[ -x /snap/bin/chromium ]]; then
        printf '%s\n' /snap/bin/chromium
        return 0
      fi
      if command -v chromium >/dev/null 2>&1; then
        command -v chromium
        return 0
      fi
      ;;
  esac
  return 1
}

if [[ "${BASH_SOURCE[0]}" != "$0" ]]; then
  return 0
fi

url="${1:-}"
if [[ -z "$url" ]]; then
  printf '%s\n' "usage: corebrum-open-url URL" >&2
  exit 2
fi

default="$(corebrum_open_url_default)"
if tree="$(swaymsg -t get_tree 2>/dev/null)"; then
  plan="$(printf '%s' "$tree" | corebrum_open_url_plan "$default")"
else
  plan="window ${default}"
fi

mode="${plan%% *}"
rest="${plan#"$mode" }"
ident=""
browser="$rest"
if [[ "$mode" == "tab" ]]; then
  ident="${rest%% *}"
  browser="${rest#"$ident" }"
fi
case "$mode" in
  tab|window) ;;
  *)
    printf '%s\n' "corebrum-open-url: could not choose a browser window" >&2
    exit 1
    ;;
esac
case "$browser" in
  firefox|chromium) ;;
  *)
    printf '%s\n' "corebrum-open-url: could not choose a browser window" >&2
    exit 1
    ;;
esac

if ! bin="$(corebrum_open_url_bin "$browser")"; then
  if bin="$(corebrum_open_url_bin firefox)"; then
    browser="firefox"
  elif bin="$(corebrum_open_url_bin chromium)"; then
    browser="chromium"
  else
    printf '%s\n' "corebrum-open-url: firefox or chromium is not installed" >&2
    exit 1
  fi
fi

if [[ "$mode" == "tab" ]]; then
  if [[ "$ident" =~ ^[0-9]+$ ]] && command -v swaymsg >/dev/null 2>&1; then
    swaymsg "[con_id=${ident}] focus" >/dev/null 2>&1 || true
  fi
  if [[ "$browser" == "firefox" ]]; then
    exec "$bin" --new-tab "$url"
  fi
  exec "$bin" "$url"
fi

exec "$bin" --new-window "$url"
