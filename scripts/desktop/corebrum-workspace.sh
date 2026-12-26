#!/usr/bin/env bash
# Keep logical workspaces 1-5 in step across every connected screen.
# Sway can show one workspace on only one output, so the laptop panel uses
# 1-5 and each extra output uses a paired set: 11-15, then 21-25.
set -euo pipefail

corebrum_workspace_plan() {
  python3 -c '
import json
import sys

action = sys.argv[1]
logical_arg = sys.argv[2] if len(sys.argv) > 2 else ""
payload = json.load(sys.stdin)
outputs = payload.get("outputs") or []
workspaces = payload.get("workspaces") or []
tree = payload.get("tree") or {}

def logical_of(name):
    try:
        number = int(str(name))
    except (TypeError, ValueError):
        return None
    if 1 <= number <= 5:
        return number
    tens, ones = divmod(number, 10)
    if tens >= 1 and 1 <= ones <= 5:
        return ones
    return None

def pair_name(index, logical):
    if index == 0:
        return str(logical)
    return str(index * 10 + logical)

def active_outputs(items):
    found = []
    for item in items:
        name = item.get("name") or ""
        if not name or name == "NOOP-1":
            continue
        if item.get("active") is False:
            continue
        found.append(item)
    return found

def order_outputs(items):
    found = active_outputs(items)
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

def quote(name):
    return "\"" + str(name).replace("\\", "\\\\").replace("\"", "\\\"") + "\""

def workspace_map(items):
    return {str(item.get("name")): item for item in items if item.get("name")}

def focused_output_name(items):
    for item in items:
        if item.get("focused"):
            return item.get("name")
    ordered = order_outputs(items)
    return ordered[0]["name"] if ordered else None

def focused_workspace_name(items):
    for item in items:
        if item.get("focused"):
            return str(item.get("name"))
    for item in items:
        if item.get("visible"):
            return str(item.get("name"))
    return None

def windows_on(node, workspace, found):
    kind = node.get("type")
    if kind == "workspace":
        workspace = str(node.get("name") or "")
    if kind in ("con", "floating_con") and node.get("pid") and workspace:
        ident = node.get("id")
        if isinstance(ident, int):
            found.setdefault(workspace, []).append(ident)
    for key in ("nodes", "floating_nodes"):
        for child in node.get(key) or []:
            windows_on(child, workspace, found)

def focused_container_output(node, output="", workspace=""):
    kind = node.get("type")
    if kind == "output":
        output = node.get("name") or output
    if kind == "workspace":
        workspace = str(node.get("name") or workspace)
    if node.get("focused") and kind in ("con", "floating_con") and node.get("pid"):
        return output, workspace
    for key in ("nodes", "floating_nodes"):
        for child in node.get(key) or []:
            found = focused_container_output(child, output, workspace)
            if found[0]:
                return found
    return "", ""

def show_workspace(target, output_name, known):
    commands = []
    existing = known.get(target)
    if existing and existing.get("output") == output_name and existing.get("visible"):
        return commands
    commands.append("focus output " + quote(output_name))
    if existing and existing.get("output") != output_name:
        commands.append("[workspace=" + target + "] move workspace to output " + quote(output_name))
    commands.append("workspace number " + target)
    return commands

def ensure_pairs(ordered, known):
    commands = []
    if len(ordered) < 2:
        return commands
    for index, output in enumerate(ordered):
        output_name = output.get("name")
        for logical in range(1, 6):
            target = pair_name(index, logical)
            existing = known.get(target)
            if existing and existing.get("output") == output_name:
                continue
            commands.extend(show_workspace(target, output_name, known))
            known[target] = {"name": target, "output": output_name, "visible": False}
    return commands

def rehome(ordered, known, root):
    commands = []
    index_of = {item.get("name"): index for index, item in enumerate(ordered)}
    windows = {}
    windows_on(root, "", windows)
    for name, item in list(known.items()):
        logical = logical_of(name)
        if logical is None:
            continue
        output_name = item.get("output")
        if output_name not in index_of:
            continue
        want = pair_name(index_of[output_name], logical)
        if want == name:
            continue
        if want not in known:
            commands.append("rename workspace " + quote(name) + " to " + quote(want))
            known[want] = {"name": want, "output": output_name, "visible": item.get("visible")}
            known.pop(name, None)
            continue
        for ident in windows.get(name, []):
            commands.append("[con_id=" + str(ident) + "] move to workspace number " + want)
        known.pop(name, None)
    return commands

def already_synced(ordered, items, logical):
    visible = {}
    for item in items:
        if item.get("visible"):
            visible[item.get("output")] = str(item.get("name"))
    for index, output in enumerate(ordered):
        if visible.get(output.get("name")) != pair_name(index, logical):
            return False
    return True

ordered = order_outputs(outputs)
known = workspace_map(workspaces)
commands = []

if action == "move":
    try:
        logical = int(logical_arg)
    except ValueError:
        sys.exit(0)
    if logical < 1 or logical > 5:
        sys.exit(0)
    output_name, _workspace = focused_container_output(tree)
    if not output_name:
        output_name = focused_output_name(outputs)
    index = 0
    for current, item in enumerate(ordered):
        if item.get("name") == output_name:
            index = current
            break
    target = pair_name(index, logical) if len(ordered) > 1 else str(logical)
    commands.append("move container to workspace number " + target)
elif action in ("switch", "sync"):
    if action == "switch":
        try:
            logical = int(logical_arg)
        except ValueError:
            sys.exit(0)
    else:
        logical = logical_of(focused_workspace_name(workspaces) or "")
    if logical is None or logical < 1 or logical > 5:
        sys.exit(0)
    commands.extend(rehome(ordered, known, tree))
    if action == "sync" and already_synced(ordered, workspaces, logical) and not commands:
        sys.exit(0)
    origin = focused_output_name(outputs)
    if len(ordered) < 2:
        commands.append("workspace number " + str(logical))
    else:
        commands.extend(ensure_pairs(ordered, known))
        for index, output in enumerate(ordered):
            commands.extend(show_workspace(pair_name(index, logical), output.get("name"), known))
        if origin:
            origin_index = 0
            for current, item in enumerate(ordered):
                if item.get("name") == origin:
                    origin_index = current
                    break
            commands.append("focus output " + quote(origin))
            commands.append("workspace number " + pair_name(origin_index, logical))
else:
    sys.exit(2)

for command in commands:
    print(command)
' "$1" "${2:-}"
}

corebrum_workspace_state() {
  python3 -c '
import json
import subprocess

def sway(kind):
    raw = subprocess.check_output(["swaymsg", "-t", kind], text=True)
    return json.loads(raw)

print(json.dumps({
    "outputs": sway("get_outputs"),
    "workspaces": sway("get_workspaces"),
    "tree": sway("get_tree"),
}))
'
}

corebrum_workspace_run() {
  local action="$1"
  local logical="${2:-}"
  local lock_dir lock_file command
  lock_dir="${XDG_RUNTIME_DIR:-/tmp}/corebrum"
  mkdir -p "$lock_dir"
  lock_file="${lock_dir}/workspace.lock"
  (
    flock 9
    while IFS= read -r command; do
      [[ -n "$command" ]] || continue
      swaymsg "$command" >/dev/null
    done < <(corebrum_workspace_state | corebrum_workspace_plan "$action" "$logical")
  ) 9>"$lock_file"
}

corebrum_workspace_watch() {
  local lock_dir lock_file
  lock_dir="${XDG_RUNTIME_DIR:-/tmp}/corebrum"
  mkdir -p "$lock_dir"
  lock_file="${lock_dir}/workspace-watch.lock"
  exec 8>"$lock_file"
  if ! flock -n 8; then
    exit 0
  fi
  corebrum_workspace_run sync
  stdbuf -oL swaymsg -t subscribe -m '["workspace","output"]' | while IFS= read -r line; do
    if [[ "$line" == *'"output":'* ]]; then
      corebrum_workspace_restart_waybar || true
    fi
    corebrum_workspace_run sync || true
  done
}

corebrum_workspace_restart_waybar() {
  local launcher=""
  if [[ -x /usr/local/bin/corebrum-waybar ]]; then
    launcher=/usr/local/bin/corebrum-waybar
  elif [[ -x "$(dirname "${BASH_SOURCE[0]}")/corebrum-waybar.sh" ]]; then
    launcher="$(dirname "${BASH_SOURCE[0]}")/corebrum-waybar.sh"
  else
    return 0
  fi
  pkill -x waybar >/dev/null 2>&1 || true
  "$launcher" >/dev/null 2>&1 &
}

usage() {
  cat <<'EOF'
Usage: corebrum-workspace switch <1-5>|move <1-5>|sync|watch|plan <switch|move|sync> [1-5]
EOF
}

if [[ "${BASH_SOURCE[0]}" != "$0" ]]; then
  return 0
fi

cmd="${1:-}"
case "$cmd" in
  switch|move)
    if [[ ! "${2:-}" =~ ^[1-5]$ ]]; then
      usage >&2
      exit 2
    fi
    corebrum_workspace_run "$cmd" "$2"
    ;;
  sync)
    corebrum_workspace_run sync
    ;;
  watch)
    corebrum_workspace_watch
    ;;
  plan)
    if [[ "${2:-}" != switch && "${2:-}" != move && "${2:-}" != sync ]]; then
      usage >&2
      exit 2
    fi
    corebrum_workspace_plan "$2" "${3:-}"
    ;;
  -h|--help|help)
    usage
    ;;
  *)
    usage >&2
    exit 2
    ;;
esac
