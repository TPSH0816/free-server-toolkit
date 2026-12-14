#!/usr/bin/env bash
# Smoke tests for traffic-guard.sh / budget-check.sh using mocked vnstat
# and systemctl. No root, no real services touched.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
PASS=0

ok() { PASS=$((PASS + 1)); echo "ok $PASS - $1"; }

# --- mocks ---------------------------------------------------------------
cat > "$TMP/vnstat" <<'MOCK'
#!/usr/bin/env bash
# Emits vnstat 2.x-shaped JSON; usage driven by MOCK_RX / MOCK_TX.
printf '{"interfaces":[{"name":"eth0","traffic":{"month":[{"rx":%s,"tx":%s}]}}]}\n' \
    "${MOCK_RX:-0}" "${MOCK_TX:-0}"
MOCK

cat > "$TMP/systemctl" <<'MOCK'
#!/usr/bin/env bash
# Records invocations; is-active result driven by MOCK_ACTIVE (0/1 exit).
echo "$*" >> "${MOCK_CALLS:?}"
if [ "$1" = "is-active" ]; then exit "${MOCK_ACTIVE:-0}"; fi
exit 0
MOCK
chmod +x "$TMP/vnstat" "$TMP/systemctl"
export TG_VNSTAT_BIN="$TMP/vnstat" TG_SYSTEMCTL_BIN="$TMP/systemctl"
export TG_LOG_FILE="$TMP/guard.log" MOCK_CALLS="$TMP/calls.log"

run_guard() { # rx tx active limit [extra args...]
    : > "$MOCK_CALLS"
    MOCK_RX="$1" MOCK_TX="$2" MOCK_ACTIVE="$3" TG_LIMIT_BYTES="$4" \
        "$ROOT/scripts/traffic-guard.sh" "${@:5}"
}

# 1. Syntax check on every script.
for f in "$ROOT"/scripts/*.sh; do bash -n "$f"; done
ok "bash -n syntax check"

# 2. Below cap + service running -> no stop/start.
out="$(run_guard 1000 2000 0 10000000)"
grep -q "already running" <<<"$out"
! grep -Eq '^(stop|start) ' "$MOCK_CALLS"
ok "below cap, running: untouched"

# 3. Over cap + service running -> stop issued.
out="$(run_guard 6000000 5000000 0 10000000)"
grep -q "cap reached: stopping" <<<"$out"
grep -q "^stop sing-box" "$MOCK_CALLS"
ok "over cap, running: service stopped"

# 4. Over cap + already stopped -> no repeated stop.
out="$(run_guard 6000000 5000000 3 10000000)"
grep -q "already stopped" <<<"$out"
! grep -Eq '^(stop|start) ' "$MOCK_CALLS"
ok "over cap, stopped: untouched"

# 5. Below cap + stopped (new month) -> start issued.
out="$(run_guard 100 200 3 10000000)"
grep -q "below cap: starting" <<<"$out"
grep -q "^start sing-box" "$MOCK_CALLS"
ok "below cap, stopped: service restarted"

# 6. Dry-run over cap -> reports but does not stop.
out="$(run_guard 6000000 5000000 0 10000000 --dry-run)"
grep -q "dry-run" <<<"$out"
! grep -Eq '^(stop|start) ' "$MOCK_CALLS"
ok "dry-run: no service change"

# 7. Custom service name via environment.
: > "$MOCK_CALLS"
out="$(MOCK_RX=9000000 MOCK_TX=2000000 MOCK_ACTIVE=0 TG_LIMIT_BYTES=10000000 TG_SERVICE=my-app \
    "$ROOT/scripts/traffic-guard.sh")"
grep -q "^stop my-app" "$MOCK_CALLS"
ok "custom TG_SERVICE honored"

# 8. Config file loading (limit from file, env unset).
cat > "$TMP/guard.conf" <<'CONF'
TG_LIMIT_BYTES=5000
TG_SERVICE=from-config
CONF
: > "$MOCK_CALLS"
out="$(MOCK_RX=4000 MOCK_TX=2000 MOCK_ACTIVE=0 "$ROOT/scripts/traffic-guard.sh" --config "$TMP/guard.conf")"
grep -q "^stop from-config" "$MOCK_CALLS"
ok "config file honored"

# 9. Invalid limit rejected.
if TG_LIMIT_BYTES=abc "$ROOT/scripts/traffic-guard.sh" 2>/dev/null; then
    echo "FAIL: invalid limit accepted" >&2; exit 1
fi
ok "invalid limit rejected"

# 10. budget-check report renders with status line.
out="$(MOCK_RX=1000000 MOCK_TX=2000000 "$ROOT/scripts/budget-check.sh" --limit 10000000)"
grep -q "Status" <<<"$out"
grep -q "eth0" <<<"$out"
ok "budget-check report"

echo "all $PASS tests passed"
