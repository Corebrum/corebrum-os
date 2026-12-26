#!/usr/bin/env bash
# Start Waybar. A user config or style under ~/.config/waybar wins over
# the system copies in /etc/corebrum/waybar. Updates replace only those
# system files. The system config pins empty workspaces to each screen so
# the external bar shows 1-5 rather than the paired Sway names 11-15.
set -euo pipefail

config_home="${XDG_CONFIG_HOME:-${HOME}/.config}"
config="${COREBRUM_WAYBAR_CONFIG:-/etc/corebrum/waybar/config.json}"
style="/etc/corebrum/waybar/style.css"
user_config=0

if [[ -f "${config_home}/waybar/config.json" ]]; then
  config="${config_home}/waybar/config.json"
  user_config=1
elif [[ -f "${config_home}/waybar/config" ]]; then
  config="${config_home}/waybar/config"
  user_config=1
fi
if [[ -f "${config_home}/waybar/style.css" ]]; then
  style="${config_home}/waybar/style.css"
fi

corebrum_waybar_runtime_config() {
  local source="$1"
  local dest="$2"
  python3 -c '
import json
import os
import subprocess
import sys

source, dest = sys.argv[1], sys.argv[2]
with open(source, encoding="utf-8") as handle:
    bars = json.load(handle)
if not isinstance(bars, list):
    bars = [bars]

def order_outputs(items):
    found = []
    for item in items:
        name = item.get("name") or ""
        if not name or name == "NOOP-1" or item.get("active") is False:
            continue
        found.append(item)
    primary = next((item for item in found if str(item.get("name") or "").startswith("eDP")), None)
    rest = [item for item in found if item is not primary]
    rest.sort(key=lambda item: (
        (item.get("rect") or {}).get("x") or 0,
        (item.get("rect") or {}).get("y") or 0,
        item.get("name") or "",
    ))
    if primary is None:
        found.sort(key=lambda item: (
            (item.get("rect") or {}).get("x") or 0,
            (item.get("rect") or {}).get("y") or 0,
            item.get("name") or "",
        ))
        return found
    return [primary] + rest

outputs = []
try:
    outputs = json.loads(subprocess.check_output(["swaymsg", "-t", "get_outputs"], text=True))
except (OSError, subprocess.CalledProcessError, json.JSONDecodeError):
    outputs = []
ordered = order_outputs(outputs)
persistent = {}
if len(ordered) <= 1:
    target = [ordered[0]["name"]] if ordered else []
    for logical in range(1, 6):
        persistent[str(logical)] = target
else:
    for index, output in enumerate(ordered):
        for logical in range(1, 6):
            name = str(logical) if index == 0 else str(index * 10 + logical)
            persistent[name] = [output["name"]]

for bar in bars:
    workspaces = bar.get("sway/workspaces")
    if isinstance(workspaces, dict) and persistent:
        workspaces["persistent-workspaces"] = persistent
        workspaces["all-outputs"] = False

os.makedirs(os.path.dirname(dest), exist_ok=True)
with open(dest, "w", encoding="utf-8") as handle:
    json.dump(bars, handle)
    handle.write("\n")
' "$source" "$dest"
}

if [[ "${COREBRUM_WAYBAR_STUB:-0}" == 1 ]]; then
  printf '%s\n' "$config"
  printf '%s\n' "$style"
  exit 0
fi

if [[ "${1:-}" == generate ]]; then
  dest="${2:-}"
  if [[ -z "$dest" ]]; then
    echo "usage: corebrum-waybar generate <config.json>" >&2
    exit 2
  fi
  corebrum_waybar_runtime_config "$config" "$dest"
  exit 0
fi

if [[ "$user_config" -eq 0 ]]; then
  runtime_dir="${XDG_RUNTIME_DIR:-/tmp}/corebrum"
  runtime_config="${runtime_dir}/waybar-config.json"
  if corebrum_waybar_runtime_config "$config" "$runtime_config"; then
    config="$runtime_config"
  fi
fi

exec waybar --config "$config" --style "$style"
