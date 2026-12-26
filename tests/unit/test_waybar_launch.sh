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

runtime="$(mktemp -d)"
fakebin="${runtime}/bin"
mkdir -p "$fakebin"
cat >"${fakebin}/swaymsg" <<'EOF'
#!/usr/bin/env bash
if [[ "$*" == *get_outputs* ]]; then
  printf '%s\n' '[{"name":"eDP-1","active":true,"rect":{"x":0,"y":0}},{"name":"DP-2","active":true,"rect":{"x":1280,"y":0}}]'
  exit 0
fi
exit 1
EOF
chmod 755 "${fakebin}/swaymsg"
unset COREBRUM_WAYBAR_STUB
export HOME="${runtime}/home"
export XDG_CONFIG_HOME="${HOME}/.config"
export COREBRUM_WAYBAR_CONFIG="${ROOT}/config/waybar/config.json"
PATH="${fakebin}:$PATH" bash "$launcher" generate "${runtime}/waybar-config.json"
python3 - "${runtime}/waybar-config.json" <<'PY'
import json, sys
loaded = json.load(open(sys.argv[1], encoding="utf-8"))
pinned = loaded[0]["sway/workspaces"]["persistent-workspaces"]
if pinned.get("1") != ["eDP-1"] or pinned.get("5") != ["eDP-1"]:
    raise SystemExit("FAIL: laptop empty workspaces are not pinned to the laptop panel")
if pinned.get("11") != ["DP-2"] or pinned.get("13") != ["DP-2"] or pinned.get("15") != ["DP-2"]:
    raise SystemExit("FAIL: external empty workspaces are not pinned to the external screen")
if "1" in pinned and pinned["1"] == []:
    raise SystemExit("FAIL: empty workspace 1 is still shown on every output")
if loaded[0]["sway/workspaces"]["format-icons"].get("13") != "3":
    raise SystemExit("FAIL: generated config lost the 13 to 3 label")
PY

rm -rf "$home" "$runtime"
echo "ok: waybar-launch"
