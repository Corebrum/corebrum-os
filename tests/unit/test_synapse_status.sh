#!/usr/bin/env bash
# Waybar Cloud reads local Synapse state and does not start the CLI.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
status="${ROOT}/scripts/desktop/corebrum-synapse-status.sh"
runtime="$(mktemp -d)"
export XDG_RUNTIME_DIR="$runtime"

fail() {
  printf 'FAIL: %s\n' "$1" >&2
  exit 1
}

if grep -q 'synapse status --json' "$status"; then
  fail "Cloud status still calls synapse status --json"
fi

export COREBRUM_SYNAPSE_STATUS_JSON='{"hardware":[{"name":"comms","running":true},{"name":"realsense","running":false}],"components":[{"name":"eyes","running":false}],"openclawGatewayActive":false}'
shown="$("$status" show)"
grep -q '"text": "Cloud"' <<<"$shown" || fail "Waybar status did not label the chip Cloud"
grep -q '"class": "connected"' <<<"$shown" || fail "connected Cloud did not mark the status connected"
grep -q 'realsense: stopped' <<<"$shown" || fail "status tooltip omitted RealSense"

export COREBRUM_SYNAPSE_STATUS_JSON=$'ROS setup noise\n{"hardware":[{"name":"comms","running":false}],"openclawGatewayActive":false}'
shown="$("$status" show)"
grep -q '"text": "Cloud"' <<<"$shown" || fail "noisy status output hid the Cloud label"

export COREBRUM_SYNAPSE_STATUS_JSON='{"absent":true}'
shown="$("$status" show)"
grep -q '"class": "absent"' <<<"$shown" || fail "missing CLI did not hide the status text"

unset COREBRUM_SYNAPSE_STATUS_JSON
fakebin="$(mktemp -d)"
pid_dir="$(mktemp -d)"
printf '#!/usr/bin/env bash\nexit 0\n' >"${fakebin}/synapse"
chmod +x "${fakebin}/synapse"
printf '%s\n' "$$" >"${pid_dir}/synapse-eyes.pid"
shown="$(COREBRUM_SYNAPSE_BIN="${fakebin}/synapse" COREBRUM_SYNAPSE_PID_DIR="$pid_dir" "$status" show)"
grep -q '"text": "Cloud"' <<<"$shown" || fail "cheap Cloud status did not label the chip Cloud"
grep -q 'eyes: running' <<<"$shown" || fail "cheap Cloud status omitted a live pidfile"

mkdir -p "${runtime}/corebrum/cloud-status.lock"
shown="$(COREBRUM_SYNAPSE_BIN="${fakebin}/synapse" COREBRUM_SYNAPSE_PID_DIR="$pid_dir" "$status" show)"
grep -q 'eyes: running' <<<"$shown" || fail "an overlapping Cloud poll did not reuse the cached chip"

rm -rf "$fakebin" "$pid_dir" "$runtime"
echo "ok: synapse-status"
