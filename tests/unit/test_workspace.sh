#!/usr/bin/env bash
# Super+1 through Super+5 switch every screen to the same logical workspace.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
script="${ROOT}/scripts/desktop/corebrum-workspace.sh"
# shellcheck source=../../scripts/desktop/corebrum-workspace.sh
source "$script"

fail=0

expect() {
  local got="$1" want="$2" message="$3"
  if [[ "$got" != "$want" ]]; then
    echo "FAIL: ${message}" >&2
    echo "got:" >&2
    printf '%s\n' "$got" >&2
    echo "want:" >&2
    printf '%s\n' "$want" >&2
    fail=1
  fi
}

dual="$(cat <<'EOF'
{
  "outputs": [
    {"name":"eDP-1","active":true,"focused":true,"rect":{"x":0,"y":0,"width":1280,"height":800}},
    {"name":"DP-2","active":true,"focused":false,"rect":{"x":1280,"y":0,"width":1920,"height":1080}}
  ],
  "workspaces": [
    {"name":"2","output":"eDP-1","visible":true,"focused":true},
    {"name":"3","output":"DP-2","visible":true,"focused":false}
  ],
  "tree": {
    "type":"root",
    "nodes":[
      {"type":"output","name":"eDP-1","nodes":[
        {"type":"workspace","name":"2","nodes":[
          {"type":"con","id":12,"pid":100,"focused":true,"nodes":[]}
        ]}
      ]},
      {"type":"output","name":"DP-2","nodes":[
        {"type":"workspace","name":"3","nodes":[
          {"type":"con","id":26,"pid":200,"focused":false,"nodes":[]}
        ]}
      ]}
    ]
  }
}
EOF
)"

single="$(cat <<'EOF'
{
  "outputs": [
    {"name":"eDP-1","active":true,"focused":true,"rect":{"x":0,"y":0,"width":1280,"height":800}}
  ],
  "workspaces": [
    {"name":"2","output":"eDP-1","visible":true,"focused":true}
  ],
  "tree": {
    "type":"root",
    "nodes":[
      {"type":"output","name":"eDP-1","nodes":[
        {"type":"workspace","name":"2","nodes":[
          {"type":"con","id":12,"pid":100,"focused":true,"nodes":[]}
        ]}
      ]}
    ]
  }
}
EOF
)"

switch_plan="$(printf '%s' "$dual" | corebrum_workspace_plan switch 1)"
if ! grep -qx 'workspace number 1' <<<"$switch_plan"; then
  echo "FAIL: Super+1 does not switch the laptop panel to workspace 1" >&2
  fail=1
fi
if ! grep -qx 'workspace number 11' <<<"$switch_plan"; then
  echo "FAIL: Super+1 does not switch the external screen to workspace 11" >&2
  fail=1
fi
if ! grep -qx 'rename workspace "3" to "13"' <<<"$switch_plan"; then
  echo "FAIL: the browser workspace on the external screen is not rehomed to 13" >&2
  fail=1
fi
if ! grep -qx 'focus output "eDP-1"' <<<"$switch_plan"; then
  echo "FAIL: the switch does not restore the laptop focus" >&2
  fail=1
fi

move_plan="$(printf '%s' "$dual" | corebrum_workspace_plan move 4)"
expect "$move_plan" "move container to workspace number 4" "moving a laptop window stays on workspace 4"

external_focus="$(python3 -c '
import json,sys
data=json.loads(sys.argv[1])
data["outputs"][0]["focused"]=False
data["outputs"][1]["focused"]=True
data["workspaces"][0]["focused"]=False
data["workspaces"][1]["focused"]=True
tree=data["tree"]["nodes"][0]["nodes"][0]["nodes"][0]
tree["focused"]=False
data["tree"]["nodes"][1]["nodes"][0]["nodes"][0]["focused"]=True
print(json.dumps(data))
' "$dual")"
external_move="$(printf '%s' "$external_focus" | corebrum_workspace_plan move 4)"
expect "$external_move" "move container to workspace number 14" "moving an external window stays on that screen"

single_switch="$(printf '%s' "$single" | corebrum_workspace_plan switch 5)"
expect "$single_switch" "workspace number 5" "one screen still switches to workspace 5"

single_move="$(printf '%s' "$single" | corebrum_workspace_plan move 3)"
expect "$single_move" "move container to workspace number 3" "one screen still moves to workspace 3"

if ! grep -q 'corebrum-workspace watch' "${ROOT}/config/sway/config"; then
  echo "FAIL: the session does not start the workspace watcher" >&2
  fail=1
fi
if ! grep -q 'format-icons' "${ROOT}/config/waybar/config.json"; then
  echo "FAIL: Waybar does not map paired workspace names to 1 through 5" >&2
  fail=1
fi

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi
echo "workspace unit tests passed"
