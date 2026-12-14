#!/usr/bin/env bash
# install.sh — Install free-server-toolkit scripts + hourly cron (root).
# Usage: sudo ./install.sh [--uninstall]
set -euo pipefail

PREFIX="${PREFIX:-/usr/local}"
BIN_DIR="$PREFIX/bin"
CONF_DIR="/etc/free-server-toolkit"
CRON_FILE="/etc/cron.d/free-server-toolkit"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [ "${1:-}" = "--uninstall" ]; then
    rm -f "$BIN_DIR/traffic-guard.sh" "$BIN_DIR/budget-check.sh" "$CRON_FILE"
    echo "uninstalled (config kept in $CONF_DIR)"
    exit 0
fi

[ "$(id -u)" -eq 0 ] || { echo "error: run as root (sudo ./install.sh)" >&2; exit 1; }
command -v vnstat >/dev/null 2>&1 || echo "warning: vnstat not found — install it first (apt install vnstat)" >&2
command -v jq >/dev/null 2>&1 || echo "warning: jq not found — install it first (apt install jq)" >&2

install -m 0755 "$SCRIPT_DIR/traffic-guard.sh" "$BIN_DIR/traffic-guard.sh"
install -m 0755 "$SCRIPT_DIR/budget-check.sh" "$BIN_DIR/budget-check.sh"

mkdir -p "$CONF_DIR"
if [ ! -f "$CONF_DIR/traffic-guard.conf" ]; then
    cp "$SCRIPT_DIR/../examples/traffic-guard.conf" "$CONF_DIR/traffic-guard.conf"
    echo "config written: $CONF_DIR/traffic-guard.conf (edit limit/service!)"
fi

cat > "$CRON_FILE" <<EOF
# free-server-toolkit: enforce monthly traffic cap hourly
0 * * * * root $BIN_DIR/traffic-guard.sh --config $CONF_DIR/traffic-guard.conf
EOF
chmod 0644 "$CRON_FILE"

echo "installed. Verify with: $BIN_DIR/traffic-guard.sh --config $CONF_DIR/traffic-guard.conf --dry-run"
