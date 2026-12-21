#!/usr/bin/env bash
# Waybar status for Corebrum Synapse. Click connects or disconnects ARC.
# The bar reads local pidfiles and process names. It does not start the
# Synapse CLI, which sources ROS and is too expensive to poll.
set -euo pipefail

corebrum_synapse_status_runtime_dir() {
  local root="${XDG_RUNTIME_DIR:-/tmp/corebrum-synapse-status-${UID}}"
  printf '%s\n' "${root}/corebrum"
}

corebrum_synapse_status_collect() {
  local pid_dir="${COREBRUM_SYNAPSE_PID_DIR:-/tmp}"
  local synapse_bin="${COREBRUM_SYNAPSE_BIN:-/usr/local/bin/synapse}"
  python3 - "$pid_dir" "$synapse_bin" <<'PY'
import json, os, subprocess, sys

pid_dir, synapse_bin = sys.argv[1], sys.argv[2]
if not os.path.isfile(synapse_bin) or not os.access(synapse_bin, os.X_OK):
    print(json.dumps({"absent": True}))
    raise SystemExit

def pid_alive(name):
    path = os.path.join(pid_dir, f"synapse-{name}.pid")
    try:
        pid = int(open(path, encoding="utf-8").read().strip())
    except (OSError, ValueError):
        return False, None
    if pid <= 0:
        return False, None
    try:
        os.kill(pid, 0)
    except OSError:
        return False, pid
    return True, pid

def pgrep(pattern):
    try:
        result = subprocess.run(
            ["pgrep", "-f", pattern],
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            text=True,
            check=False,
        )
    except OSError:
        return False, None
    if result.returncode != 0 or not result.stdout.strip():
        return False, None
    try:
        pid = int(result.stdout.strip().splitlines()[0])
    except ValueError:
        return True, None
    return True, pid

components = []
for name in ("camera", "sim", "mcp", "rosbridge", "eyes", "desktop"):
    alive, pid = pid_alive(name)
    components.append({"name": name, "running": alive, "pid": pid if alive else None})

hardware = []
for name, pattern in (
    ("comms", "comms.js"),
    ("motors", "motors-"),
    ("camera2d", "camera-2d-ros.js"),
    ("realsense", "realsense2_camera_node"),
    ("battery", "synapse_bringup.linux_sysfs_battery"),
    ("mapping", "[r]tabmap_nav2.launch.py"),
):
    running, pid = pgrep(pattern)
    hardware.append({"name": name, "running": running, "pid": pid if running else None})

gateway = False
try:
    result = subprocess.run(
        ["systemctl", "--user", "is-active", "openclaw-gateway.service"],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        timeout=2,
        check=False,
    )
    gateway = result.returncode == 0
except (OSError, subprocess.TimeoutExpired):
    gateway = False

print(json.dumps({
    "components": components,
    "hardware": hardware,
    "openclawGatewayActive": gateway,
}))
PY
}

corebrum_synapse_status_raw() {
  if [[ -n "${COREBRUM_SYNAPSE_STATUS_JSON:-}" ]]; then
    printf '%s\n' "$COREBRUM_SYNAPSE_STATUS_JSON"
    return 0
  fi
  corebrum_synapse_status_collect
}

corebrum_synapse_status_format() {
  # Waybar hides the module when this command fails, which leaves a blank
  # clickable gap. Always emit one JSON object, with the word Cloud when
  # the CLI is installed.
  local raw="$1"
  printf '%s\n' "$raw" | python3 -c "$(cat <<'PY'
import json, sys
blob = sys.stdin.read()
raw = None
try:
    raw = json.loads(blob)
except json.JSONDecodeError:
    decoder = json.JSONDecoder()
    for index, char in enumerate(blob):
        if char != "{":
            continue
        try:
            raw, _end = decoder.raw_decode(blob[index:])
            break
        except json.JSONDecodeError:
            raw = None
if not isinstance(raw, dict):
    print(json.dumps({"text": "Cloud", "tooltip": "Corebrum Cloud", "class": "idle"}))
    raise SystemExit
if raw.get("absent"):
    print(json.dumps({"text": "", "tooltip": "Corebrum Synapse is not installed", "class": "absent"}))
    raise SystemExit
lines = []
connected = False
for item in raw.get("hardware", []) + raw.get("components", []):
    if not isinstance(item, dict):
        continue
    name = str(item.get("name", ""))
    running = bool(item.get("running"))
    if name == "comms":
        connected = running
    state = "running" if running else "stopped"
    lines.append(f"{name}: {state}")
gateway = "running" if raw.get("openclawGatewayActive") else "stopped"
lines.append(f"openclaw: {gateway}")
print(json.dumps({
    "text": "Cloud",
    "tooltip": "\n".join(lines) if lines else "Corebrum Cloud",
    "class": "connected" if connected else "idle",
}))
PY
)" || printf '%s\n' '{"text":"Cloud","tooltip":"Corebrum Cloud","class":"idle"}'
}

corebrum_synapse_status_print() {
  local runtime lock cache raw formatted
  runtime="$(corebrum_synapse_status_runtime_dir)"
  mkdir -p "$runtime"
  lock="${runtime}/cloud-status.lock"
  cache="${runtime}/cloud-status.json"

  if [[ -n "${COREBRUM_SYNAPSE_STATUS_JSON:-}" ]]; then
    corebrum_synapse_status_format "$(corebrum_synapse_status_raw 2>/dev/null || true)"
    return 0
  fi

  if ! mkdir "$lock" 2>/dev/null; then
    if [[ -f "$cache" ]]; then
      cat "$cache"
    else
      printf '%s\n' '{"text":"Cloud","tooltip":"Corebrum Cloud","class":"idle"}'
    fi
    return 0
  fi

  raw="$(corebrum_synapse_status_raw 2>/dev/null || true)"
  formatted="$(corebrum_synapse_status_format "$raw")"
  printf '%s\n' "$formatted" >"$cache"
  rmdir "$lock" 2>/dev/null || true
  printf '%s\n' "$formatted"
}

corebrum_synapse_status_click() {
  # Same Cloud wizard as Super+Space Corebrum Cloud.
  if [[ "${COREBRUM_SYNAPSE_STATUS_STUB:-0}" == 1 ]]; then
    printf 'corebrum-arc-menu open\n'
    return 0
  fi
  if [[ -x /usr/local/bin/corebrum-arc-menu ]]; then
    exec /usr/local/bin/corebrum-arc-menu open
  fi
  if [[ ! -x /usr/local/bin/synapse ]]; then
    notify-send "Corebrum Cloud" "Corebrum Synapse is not installed" || true
    return 0
  fi
  notify-send "Corebrum Cloud" "Corebrum Cloud menu is not installed" || true
}

cmd="${1:-}"
case "$cmd" in
  click) corebrum_synapse_status_click ;;
  "" | show) corebrum_synapse_status_print ;;
  *)
    printf 'Usage: corebrum-synapse-status [show|click]\n' >&2
    exit 1
    ;;
esac
