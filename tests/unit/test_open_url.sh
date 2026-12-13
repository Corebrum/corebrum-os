#!/usr/bin/env bash
# A terminal link stays on the focused workspace.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
script="${ROOT}/scripts/desktop/corebrum-open-url.sh"
# shellcheck source=../../scripts/desktop/corebrum-open-url.sh
source "$script"

fail=0

expect() {
  local got="$1" want="$2" message="$3"
  if [[ "$got" != "$want" ]]; then
    echo "FAIL: ${message} (got ${got:-<none>}, want ${want})" >&2
    fail=1
  fi
}

plan() {
  local default="$1"
  local tree="$2"
  printf '%s' "$tree" | corebrum_open_url_plan "$default"
}

# Firefox is on workspace 1. The terminal is focused on workspace 2.
elsewhere="$(cat <<'EOF'
{"type":"root","nodes":[{"type":"output","nodes":[
  {"type":"workspace","name":"1","nodes":[
    {"type":"con","id":10,"app_id":"firefox_firefox","focused":false,"name":"Docs — Mozilla Firefox","nodes":[]}
  ]},
  {"type":"workspace","name":"2","nodes":[
    {"type":"con","id":20,"app_id":"kitty","focused":true,"name":"terminal","nodes":[]}
  ]}
]}]}
EOF
)"
expect "$(plan firefox "$elsewhere")" "window firefox" "firefox on another workspace opens a new window"

# The browser is already on the focused workspace.
here="$(cat <<'EOF'
{"type":"root","nodes":[{"type":"output","nodes":[
  {"type":"workspace","name":"2","nodes":[
    {"type":"con","id":20,"app_id":"kitty","focused":true,"nodes":[]},
    {"type":"con","id":21,"app_id":"firefox","focused":false,"nodes":[]}
  ]}
]}]}
EOF
)"
expect "$(plan firefox "$here")" "tab 21 firefox" "firefox on this workspace opens a tab"

# Chromium is the only browser, and it is on another workspace.
chrome_elsewhere="$(cat <<'EOF'
{"type":"root","nodes":[{"type":"output","nodes":[
  {"type":"workspace","name":"1","nodes":[
    {"type":"con","id":30,"app_id":"chromium_chromium","focused":false,"nodes":[]}
  ]},
  {"type":"workspace","name":"3","nodes":[
    {"type":"con","id":31,"app_id":"kitty","focused":true,"nodes":[]}
  ]}
]}]}
EOF
)"
expect "$(plan firefox "$chrome_elsewhere")" "window chromium" "a running chromium opens the new window"

# Both browsers are on other workspaces. The desktop default breaks the tie.
both="$(cat <<'EOF'
{"type":"root","nodes":[{"type":"output","nodes":[
  {"type":"workspace","name":"1","nodes":[
    {"type":"con","id":10,"app_id":"firefox_firefox","focused":false,"nodes":[]},
    {"type":"con","id":11,"app_id":"chromium","focused":false,"nodes":[]}
  ]},
  {"type":"workspace","name":"4","nodes":[
    {"type":"con","id":40,"app_id":"kitty","focused":true,"nodes":[]}
  ]}
]}]}
EOF
)"
expect "$(plan chromium "$both")" "window chromium" "both browsers elsewhere follow the default"

# No browser is open.
empty="$(cat <<'EOF'
{"type":"root","nodes":[{"type":"output","nodes":[
  {"type":"workspace","name":"1","nodes":[
    {"type":"con","id":1,"app_id":"kitty","focused":true,"nodes":[]}
  ]}
]}]}
EOF
)"
expect "$(plan chromium "$empty")" "window chromium" "no browser uses the desktop default"

# Both browsers share the focused workspace. The focused one wins.
shared="$(cat <<'EOF'
{"type":"root","nodes":[{"type":"output","nodes":[
  {"type":"workspace","name":"1","nodes":[
    {"type":"con","id":10,"app_id":"firefox","focused":false,"nodes":[]},
    {"type":"con","id":11,"app_id":"chromium","focused":true,"nodes":[]}
  ]}
]}]}
EOF
)"
expect "$(plan firefox "$shared")" "tab 11 chromium" "the focused browser on this workspace gets the tab"

# A browser floating on this workspace counts. One in the scratchpad does not.
floating="$(cat <<'EOF'
{"type":"root","nodes":[{"type":"output","nodes":[
  {"type":"workspace","name":"2","nodes":[
    {"type":"con","id":20,"app_id":"kitty","focused":true,"nodes":[]}
  ],"floating_nodes":[
    {"type":"floating_con","id":22,"app_id":"firefox","focused":false,"nodes":[]}
  ]},
  {"type":"workspace","name":"__i3_scratch","nodes":[
    {"type":"con","id":90,"app_id":"chromium","focused":false,"nodes":[]}
  ]}
]}]}
EOF
)"
expect "$(plan chromium "$floating")" "tab 22 firefox" "a floating browser on this workspace gets the tab"

# An XWayland Firefox window is recognized by its class.
xwayland="$(cat <<'EOF'
{"type":"root","nodes":[{"type":"output","nodes":[
  {"type":"workspace","name":"1","nodes":[
    {"type":"con","id":10,"app_id":null,"window_properties":{"class":"Firefox"},"focused":false,"nodes":[]}
  ]},
  {"type":"workspace","name":"2","nodes":[
    {"type":"con","id":20,"app_id":"kitty","focused":true,"nodes":[]}
  ]}
]}]}
EOF
)"
expect "$(plan firefox "$xwayland")" "window firefox" "an XWayland Firefox on another workspace opens a new window"

if ! grep -q '^open_url_with /usr/local/bin/corebrum-open-url$' "${ROOT}/config/kitty/kitty.conf"; then
  echo "FAIL: kitty does not open links with corebrum-open-url" >&2
  fail=1
fi
if ! grep -q 'corebrum-open-url.sh" /usr/local/bin/corebrum-open-url' "${ROOT}/scripts/lib/desktop.sh"; then
  echo "FAIL: the desktop install does not install corebrum-open-url" >&2
  fail=1
fi
if [[ "$(grep -c '/usr/local/bin/corebrum-open-url' "${ROOT}/scripts/lib/desktop.sh")" -lt 2 ]]; then
  echo "FAIL: uninstall does not remove corebrum-open-url" >&2
  fail=1
fi
if ! grep -q 'current workspace' "${ROOT}/config/getting-started/desktop.html"; then
  echo "FAIL: Getting Started does not describe workspace links" >&2
  fail=1
fi

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi
echo "ok"
