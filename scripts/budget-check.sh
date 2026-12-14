#!/usr/bin/env bash
# budget-check.sh — Human-readable monthly usage report for a capped server.
#
# Prints this month's vnstat traffic, the configured cap, remaining budget,
# and a simple end-of-month projection based on the current daily average.
# Read-only: never starts or stops anything. Pair it with traffic-guard.sh
# (enforcement) and your cloud provider's budget alerts (billing watch).
#
# Usage: budget-check.sh [--limit BYTES] [--interface IFACE] [--help]
set -euo pipefail

LIMIT_BYTES="${TG_LIMIT_BYTES:-1980000000000}"
INTERFACE="${TG_INTERFACE:-}"
VNSTAT_BIN="${TG_VNSTAT_BIN:-vnstat}"

usage() {
    cat <<'EOF'
Usage: budget-check.sh [--limit BYTES] [--interface IFACE] [--help]

Reports monthly traffic vs. cap with an end-of-month projection.
Environment: TG_LIMIT_BYTES, TG_INTERFACE, TG_VNSTAT_BIN.
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        --limit) [ $# -ge 2 ] || { echo "error: --limit needs bytes" >&2; exit 1; }
                 LIMIT_BYTES="$2"; shift 2 ;;
        --interface) [ $# -ge 2 ] || { echo "error: --interface needs a name" >&2; exit 1; }
                 INTERFACE="$2"; shift 2 ;;
        --help|-h) usage; exit 0 ;;
        *) echo "error: unknown argument: $1" >&2; exit 1 ;;
    esac
done

case "$LIMIT_BYTES" in
    ''|*[!0-9]*) echo "error: limit must be a positive integer" >&2; exit 1 ;;
esac

command -v "$VNSTAT_BIN" >/dev/null 2>&1 || { echo "error: vnstat not found" >&2; exit 2; }
command -v jq >/dev/null 2>&1 || { echo "error: jq is required" >&2; exit 2; }

VNSTAT_JSON="$("$VNSTAT_BIN" --json m 2>/dev/null)" || { echo "error: vnstat read failed" >&2; exit 2; }

if [ -n "$INTERFACE" ]; then
    IFACE_FILTER=".interfaces[] | select(.name == \"$INTERFACE\")"
else
    IFACE_FILTER=".interfaces[0]"
fi

read -r IFACE_NAME RX_BYTES TX_BYTES <<EOF
$(printf '%s' "$VNSTAT_JSON" | jq -r "$IFACE_FILTER | [.name, .traffic.month[-1].rx, .traffic.month[-1].tx] | @tsv")
EOF
[ -n "${IFACE_NAME:-}" ] || { echo "error: no vnstat data" >&2; exit 2; }

TOTAL_BYTES=$((RX_BYTES + TX_BYTES))
REMAINING_BYTES=$((LIMIT_BYTES - TOTAL_BYTES))
DAY_OF_MONTH="$(date '+%-d')"
DAYS_IN_MONTH="$(date -d "$(date '+%Y-%m-01') +1 month -1 day" '+%-d' 2>/dev/null || echo 30)"

awk -v total="$TOTAL_BYTES" -v limit="$LIMIT_BYTES" -v day="$DAY_OF_MONTH" -v dim="$DAYS_IN_MONTH" \
    -v iface="$IFACE_NAME" -v rx="$RX_BYTES" -v tx="$TX_BYTES" -v rem="$REMAINING_BYTES" '
function human(b,   u, i, v) {
    split("B KiB MiB GiB TiB", u, " "); i = 1; v = b;
    while (v >= 1024 && i < 5) { v /= 1024; i++ }
    return sprintf("%.2f %s", v, u[i]);
}
BEGIN {
    pct = (limit > 0) ? total * 100 / limit : 0;
    projected = (day > 0) ? total / day * dim : total;
    printf "Interface : %s\n", iface;
    printf "Inbound   : %s\n", human(rx);
    printf "Outbound  : %s\n", human(tx);
    printf "Total     : %s of %s (%.1f%%)\n", human(total), human(limit), pct;
    printf "Remaining : %s\n", human(rem > 0 ? rem : 0);
    printf "Projected : %s by month end (day %d of %d, linear)\n", human(projected), day, dim;
    if (total >= limit)      print "Status    : OVER CAP — traffic-guard should have stopped the service";
    else if (projected > limit) print "Status    : WARNING — on pace to exceed the cap";
    else                     print "Status    : OK";
}'
