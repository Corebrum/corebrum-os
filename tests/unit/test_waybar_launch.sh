#!/usr/bin/env bash
# Waybar uses a per-user config or style when those files exist.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
launcher="${ROOT}/scripts/desktop/corebrum-waybar.sh"
home="$(mktemp -d)"
export HOME="$home"
export XDG_CONFIG_HOME="${home}/.config"
export COREBRUM_WAYBAR_STUB=1

fail() {
  printf 'FAIL: %s\n' "$1" >&2
  exit 1
}

output="$(bash "$launcher")"
if [[ "$output" != $'/etc/corebrum/waybar/config.json\n/etc/corebrum/waybar/style.css' ]]; then
  fail "missing user files did not keep the system Waybar config (${output})"
fi

mkdir -p "${XDG_CONFIG_HOME}/waybar"
printf '{}\n' >"${XDG_CONFIG_HOME}/waybar/config.json"
output="$(bash "$launcher")"
if [[ "$output" != "${XDG_CONFIG_HOME}/waybar/config.json"$'\n/etc/corebrum/waybar/style.css' ]]; then
  fail "a user Waybar config was ignored (${output})"
fi

printf '/* user */\n' >"${XDG_CONFIG_HOME}/waybar/style.css"
output="$(bash "$launcher")"
if [[ "$output" != "${XDG_CONFIG_HOME}/waybar/config.json"$'\n'"${XDG_CONFIG_HOME}/waybar/style.css" ]]; then
  fail "a user Waybar style was ignored (${output})"
fi

rm -f "${XDG_CONFIG_HOME}/waybar/config.json"
printf '{}\n' >"${XDG_CONFIG_HOME}/waybar/config"
output="$(bash "$launcher")"
if [[ "$output" != "${XDG_CONFIG_HOME}/waybar/config"$'\n'"${XDG_CONFIG_HOME}/waybar/style.css" ]]; then
  fail "a user Waybar config without .json was ignored (${output})"
fi

rm -rf "$home"
echo "ok: waybar-launch"
