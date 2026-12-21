#!/usr/bin/env bash
# Start Waybar. A user config or style under ~/.config/waybar wins over
# the system copies in /etc/corebrum/waybar. Updates replace only those
# system files.
set -euo pipefail

config_home="${XDG_CONFIG_HOME:-${HOME}/.config}"
config="/etc/corebrum/waybar/config.json"
style="/etc/corebrum/waybar/style.css"

if [[ -f "${config_home}/waybar/config.json" ]]; then
  config="${config_home}/waybar/config.json"
elif [[ -f "${config_home}/waybar/config" ]]; then
  config="${config_home}/waybar/config"
fi
if [[ -f "${config_home}/waybar/style.css" ]]; then
  style="${config_home}/waybar/style.css"
fi

if [[ "${COREBRUM_WAYBAR_STUB:-0}" == 1 ]]; then
  printf '%s\n' "$config"
  printf '%s\n' "$style"
  exit 0
fi

exec waybar --config "$config" --style "$style"
