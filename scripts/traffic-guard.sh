#!/usr/bin/env bash
# traffic-guard.sh — Monthly traffic cap guard for free / credit-funded servers.
#
# Reads the current month's inbound+outbound traffic from vnstat and stops a
# systemd service when usage reaches the configured cap, so a free-tier or
# credit-funded instance never silently runs into metered overage billing.
# When a new month starts and usage drops below the cap, the service is
# started again automatically.
#
# Usage:
#   traffic-guard.sh [--config FILE] [--dry-run] [--help]
#
# Configuration (environment variables or config file, env wins):
#   TG_LIMIT_BYTES   Monthly cap in bytes (default: 1980000000000 = 1.98 TB)
#   TG_SERVICE       systemd service to stop/start (default: sing-box)
#   TG_INTERFACE     Network interface vnstat monitors (default: auto-detect)
#   TG_LOG_FILE      Log file path (default: /var/log/traffic-guard.log)
#   TG_VNSTAT_BIN    vnstat binary (default: vnstat)
#   TG_SYSTEMCTL_BIN systemctl binary (default: systemctl)
#
# Exit codes: 0 ok, 1 usage/config error, 2 dependency or data error.
set -euo pipefail

DRY_RUN=0
CONFIG_FILE=""

usage() {
    cat <<'EOF'
Usage: traffic-guard.sh [--config FILE] [--dry-run] [--help]

Stops a systemd service when this month's vnstat traffic (in+out) reaches
the cap, and starts it again when usage falls below the cap (new month).

Options:
  --config FILE   Load KEY=VALUE settings from FILE
  --dry-run       Print what would happen without changing the service
  --help          Show this help

Environment:
  TG_LIMIT_BYTES   Monthly cap in bytes (default 1980000000000)
  TG_SERVICE       systemd service name   (default sing-box)
  TG_INTERFACE     vnstat interface       (default: first vnstat interface)
  TG_LOG_FILE      log file               (default /var/log/traffic-guard.log)
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        --config)
            [ $# -ge 2 ] || { echo "error: --config needs a file" >&2; exit 1; }
            CONFIG_FILE="$2"; shift 2 ;;
        --dry-run) DRY_RUN=1; shift ;;
        --help|-h) usage; exit 0 ;;
        *) echo "error: unknown argument: $1" >&2; usage >&2; exit 1 ;;
    esac
done

# Load config file first; environment variables take precedence.
if [ -n "$CONFIG_FILE" ]; then
    [ -f "$CONFIG_FILE" ] || { echo "error: config file not found: $CONFIG_FILE" >&2; exit 1; }
    while IFS='=' read -r key value; do
        key="$(printf '%s' "$key" | tr -d '[:space:]')"
        value="$(printf '%s' "$value" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e 's/^"//' -e 's/"$//')"
        case "$key" in
            ''|'#'*) continue ;;
            TG_LIMIT_BYTES|TG_SERVICE|TG_INTERFACE|TG_LOG_FILE|TG_VNSTAT_BIN|TG_SYSTEMCTL_BIN)
                # Only set when the environment does not already define it.
                if [ -z "${!key:-}" ]; then
                    printf -v "$key" '%s' "$value"
                    export "$key"
                fi
                ;;
            *) echo "warning: ignoring unknown config key: $key" >&2 ;;
        esac
    done < "$CONFIG_FILE"
fi

LIMIT_BYTES="${TG_LIMIT_BYTES:-1980000000000}"
SERVICE="${TG_SERVICE:-sing-box}"
INTERFACE="${TG_INTERFACE:-}"
LOG_FILE="${TG_LOG_FILE:-/var/log/traffic-guard.log}"
VNSTAT_BIN="${TG_VNSTAT_BIN:-vnstat}"
SYSTEMCTL_BIN="${TG_SYSTEMCTL_BIN:-systemctl}"

case "$LIMIT_BYTES" in
    ''|*[!0-9]*) echo "error: TG_LIMIT_BYTES must be a positive integer, got: $LIMIT_BYTES" >&2; exit 1 ;;
esac
[ "$LIMIT_BYTES" -gt 0 ] || { echo "error: TG_LIMIT_BYTES must be > 0" >&2; exit 1; }

log() {
    local line
    line="$(date '+%Y-%m-%d %H:%M:%S') $*"
    echo "$line"
    if [ "$DRY_RUN" -eq 0 ]; then
        # Best effort: never fail the guard because logging failed.
        printf '%s\n' "$line" >> "$LOG_FILE" 2>/dev/null || true
    fi
}

command -v "$VNSTAT_BIN" >/dev/null 2>&1 || { echo "error: vnstat not found: $VNSTAT_BIN" >&2; exit 2; }
command -v jq >/dev/null 2>&1 || { echo "error: jq is required" >&2; exit 2; }

# Fetch monthly traffic as JSON. vnstat >= 2.0 supports --json.
if ! VNSTAT_JSON="$("$VNSTAT_BIN" --json m 2>/dev/null)"; then
    echo "error: failed to read vnstat monthly data" >&2
    exit 2
fi

# Pick the interface entry: named one if configured, otherwise the first.
if [ -n "$INTERFACE" ]; then
    IFACE_FILTER=".interfaces[] | select(.name == \"$INTERFACE\")"
else
    IFACE_FILTER=".interfaces[0]"
fi

read -r IFACE_NAME RX_BYTES TX_BYTES <<EOF
$(printf '%s' "$VNSTAT_JSON" | jq -r "$IFACE_FILTER | [.name, .traffic.month[-1].rx, .traffic.month[-1].tx] | @tsv")
EOF

if [ -z "${IFACE_NAME:-}" ] || [ -z "${RX_BYTES:-}" ] || [ -z "${TX_BYTES:-}" ]; then
    echo "error: no vnstat monthly data${INTERFACE:+ for interface $INTERFACE}" >&2
    exit 2
fi

TOTAL_BYTES=$((RX_BYTES + TX_BYTES))
log "interface=$IFACE_NAME rx=$RX_BYTES tx=$TX_BYTES total=$TOTAL_BYTES limit=$LIMIT_BYTES service=$SERVICE dry_run=$DRY_RUN"

service_is_active() {
    "$SYSTEMCTL_BIN" is-active --quiet "$SERVICE" 2>/dev/null
}

if [ "$TOTAL_BYTES" -ge "$LIMIT_BYTES" ]; then
    if service_is_active; then
        log "cap reached: stopping $SERVICE"
        if [ "$DRY_RUN" -eq 1 ]; then
            log "[dry-run] would run: $SYSTEMCTL_BIN stop $SERVICE"
        else
            "$SYSTEMCTL_BIN" stop "$SERVICE"
        fi
    else
        log "cap reached: $SERVICE already stopped, nothing to do"
    fi
else
    if service_is_active; then
        log "below cap: $SERVICE already running, nothing to do"
    else
        log "below cap: starting $SERVICE"
        if [ "$DRY_RUN" -eq 1 ]; then
            log "[dry-run] would run: $SYSTEMCTL_BIN start $SERVICE"
        else
            "$SYSTEMCTL_BIN" start "$SERVICE"
        fi
    fi
fi
