#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
portal="${ROOT}/config/xdg/hyprland-portals.conf"
waybar="${ROOT}/config/waybar/config.json"

if ! grep -q 'Managed by Corebrum OS' "$portal"; then
  echo "FAIL: portal config is not marked as Corebrum-owned" >&2
  exit 1
fi
if ! grep -q 'org.freedesktop.impl.portal.ScreenCast=wlr' "$portal"; then
  echo "FAIL: portal config does not select the wlr screen cast" >&2
  exit 1
fi
if grep -Eq '^(default=hyprland|[A-Za-z.]+=hyprland)$' "$portal"; then
  echo "FAIL: portal config must not prefer the PPA hyprland portal" >&2
  exit 1
fi

python3 - "$waybar" <<'PY'
import json, sys
loaded = json.load(open(sys.argv[1], encoding="utf-8"))
bars = loaded if isinstance(loaded, list) else [loaded]
cfg = next((bar for bar in bars if "modules-right" in bar), None)
if cfg is None:
    raise SystemExit("FAIL: waybar has no top bar")
right = cfg.get("modules-right", [])
for name in ("pulseaudio", "battery", "custom/cloud", "tray"):
    if name not in right:
        raise SystemExit(f"FAIL: waybar modules-right missing {name}")
    if name not in cfg:
        raise SystemExit(f"FAIL: waybar missing {name} settings")
if "bluetooth" in right or "bluetooth" in cfg:
    raise SystemExit("FAIL: waybar still shows a Bluetooth status beside the Blueman tray icon")
left = cfg.get("modules-left", [])
if left != ["sway/workspaces"]:
    raise SystemExit(f"FAIL: waybar modules-left is {left!r}")
persistent = cfg.get("sway/workspaces", {}).get("persistent-workspaces", {})
for name in ("1", "2", "3", "4", "5"):
    if name not in persistent:
        raise SystemExit(f"FAIL: workspace {name} is not kept on the bar")
workspaces = cfg.get("sway/workspaces", {})
if workspaces.get("all-outputs") is not False:
    raise SystemExit("FAIL: each bar should list the workspaces on that screen")
if workspaces.get("format") != "{icon}":
    raise SystemExit("FAIL: workspace labels are not taken from format-icons")
icons = workspaces.get("format-icons", {})
if icons.get("1") != "1" or icons.get("13") != "3" or icons.get("25") != "5":
    raise SystemExit("FAIL: paired workspaces are not shown as 1 through 5")
if "rewrite" in workspaces:
    raise SystemExit("FAIL: sway/workspaces does not use rewrite")
tagline = next((bar for bar in bars if bar.get("name") == "tagline"), None)
if tagline is None:
    raise SystemExit("FAIL: waybar has no tagline bar")
text = tagline.get("custom/tagline", {}).get("format", "")
if text != "Corebrum: The Physical AI Operating System":
    raise SystemExit(f"FAIL: tagline text is {text!r}")
PY

if ! grep -q '#workspaces button.focused' "${ROOT}/config/waybar/style.css"; then
  echo "FAIL: the focused workspace number is not marked" >&2
  exit 1
fi
if ! grep -q '#workspaces button.visible' "${ROOT}/config/waybar/style.css"; then
  echo "FAIL: the workspace showing on an unfocused screen is not marked" >&2
  exit 1
fi
python3 - "$waybar" <<'PY'
import json, sys
loaded = json.load(open(sys.argv[1], encoding="utf-8"))
bars = loaded if isinstance(loaded, list) else [loaded]
cfg = next((bar for bar in bars if "custom/cloud" in bar), None)
interval = cfg.get("custom/cloud", {}).get("interval")
if interval != 30:
    raise SystemExit(f"FAIL: Cloud widget interval is {interval!r}, not 30")
PY
if grep -q 'synapse status --json' "${ROOT}/scripts/desktop/corebrum-synapse-status.sh"; then
  echo "FAIL: the Cloud widget still starts synapse status --json" >&2
  exit 1
fi
if ! grep -q '/usr/local/bin/corebrum-waybar' "${ROOT}/scripts/lib/desktop.sh"; then
  echo "FAIL: desktop install does not ship the Waybar launcher" >&2
  exit 1
fi
if ! grep -q '/usr/local/bin/corebrum-waybar' "${ROOT}/scripts/lib/services.sh"; then
  echo "FAIL: session refresh does not start the Waybar launcher" >&2
  exit 1
fi

echo "ok: services-config"
