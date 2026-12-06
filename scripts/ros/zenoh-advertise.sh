#!/usr/bin/env bash
# Publish the fleet Zenoh hub on Avahi so a sensor pack can dial it.
# Usage: zenoh-advertise.sh [tcp/host:port]
set -euo pipefail

service_dir="${COREBRUM_AVAHI_SERVICES:-/etc/avahi/services}"
service_file="${service_dir}/corebrum-zenoh.service"

normalize_hub() {
  local raw="$1"
  raw="${raw#tcp://}"
  raw="${raw#tcp/}"
  printf 'tcp/%s\n' "$raw"
}

lan_ipv4() {
  ip -4 -o addr show scope global 2>/dev/null | awk '{print $4}' | cut -d/ -f1 | head -n 1
}

hub="${1:-}"
if [[ -z "$hub" && -f /etc/corebrum/zenoh/router ]]; then
  hub="$(tr -d '[:space:]' < /etc/corebrum/zenoh/router)"
fi
if [[ -z "$hub" || "$hub" == *127.0.0.1* || "$hub" == *localhost* ]]; then
  ip4="$(lan_ipv4 || true)"
  if [[ -n "${ip4:-}" ]]; then
    hub="tcp/${ip4}:7447"
  fi
fi
if [[ -z "$hub" ]]; then
  printf 'zenoh advertise: no hub endpoint\n' >&2
  exit 1
fi
hub="$(normalize_hub "$hub")"
host="${hub#tcp/}"
port="${host##*:}"
host="${host%:*}"
if [[ -z "$host" || ! "$port" =~ ^[0-9]+$ ]]; then
  printf 'zenoh advertise: expected tcp/host:port, got %s\n' "$hub" >&2
  exit 1
fi

if [[ ! -d "$service_dir" ]]; then
  printf 'zenoh advertise: %s is missing (install avahi-daemon). Hub would be %s\n' "$service_dir" "$hub" >&2
  exit 0
fi

tmp="$(mktemp)"
cat >"$tmp" <<EOF
<?xml version="1.0" standalone='no'?>
<!DOCTYPE service-group SYSTEM "avahi-service.dtd">
<service-group>
  <name>corebrum</name>
  <service>
    <type>_corebrum-zenoh._tcp</type>
    <port>${port}</port>
    <txt-record>hub=${hub}</txt-record>
  </service>
</service-group>
EOF
install -m 644 "$tmp" "$service_file"
rm -f "$tmp"
if command -v systemctl >/dev/null 2>&1 && systemctl is-active --quiet avahi-daemon 2>/dev/null; then
  systemctl reload avahi-daemon || true
fi
printf 'advertised %s as _corebrum-zenoh._tcp\n' "$hub"
