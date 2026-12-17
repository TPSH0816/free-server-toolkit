# free-server-toolkit

Anti-overbilling toolkit for free-tier and credit-funded cloud servers.

[中文 README](README.md)

## Why

Most free tiers and credit plans share a trap: **traffic overage does not
stop your server — it bills you per gigabyte.** Provider budget alerts only
send email; by the time you read it, the charge already exists.

This toolkit enforces a hard local cap:

- **traffic-guard.sh** — hourly vnstat check (inbound + outbound). At the
  cap it stops your service; next month, when usage resets, it starts it
  again. Below the cap it never touches the service.
- **budget-check.sh** — read-only usage report with a month-end projection.
- **docs/billing-guardrails.md** — the three-layer watch method (budget
  alert + monthly billing review + credit-expiry cleanup).

## Quick start

Requires `vnstat` ≥ 2.0, `jq`, systemd.

```bash
sudo apt update && sudo apt install -y vnstat jq
sudo systemctl enable --now vnstat

git clone https://github.com/tpsh0816/free-server-toolkit.git
cd free-server-toolkit
sudo ./scripts/install.sh
```

Edit `/etc/free-server-toolkit/traffic-guard.conf` (set the cap slightly
below your plan allowance, e.g. 1.98 TB for a 2 TB plan), verify with
`--dry-run`, and let the installed cron entry enforce it hourly.

## How it works

1. Reads monthly `rx + tx` from `vnstat --json m` (the same in+out basis
   most providers meter).
2. At/over cap and service running → `systemctl stop`; below cap and
   service stopped → `systemctl start`.
3. Logs every check to `/var/log/traffic-guard.log`.

vnstat counts from install time, so install it early.

## Caveats

- Leave headroom below your allowance (1.8–1.98 TB for a 2 TB plan):
  checks run hourly, so a busy hour can add traffic between checks.
- Only the configured service is stopped, never the machine; fixed
  plan fees still come out of your credits.
- Pair this with a provider budget alert and monthly billing review
  ([docs/billing-guardrails.md](docs/billing-guardrails.md)) — a local
  script alone is not enough.
- Uninstall: `sudo ./scripts/install.sh --uninstall` (keeps config).

## Compatibility

| Environment | Status | Notes |
|-------------|--------|-------|
| Debian 11 / 12 | ✅ verified | Development and live use |
| Ubuntu 22.04 / 24.04 | ✅ expected | CI covers 22.04 / latest; same deps |
| Other systemd distros | ⚠️ untested | Needs vnstat ≥ 2.0, jq; cron paths may differ |
| No systemd (Alpine / OpenRC) | ❌ unsupported | Service control uses `systemctl` |
| Inside a container | ❌ not applicable | Meter traffic on the host |

Dependencies: `vnstat` ≥ 2.0 (JSON output), `jq`, systemd, cron.

## FAQ

**What cap should I set?**
Slightly below your plan allowance: 1.8–1.98 TB for a 2 TB plan.
Checks run hourly, so leave headroom for a busy hour. Most providers
meter inbound + outbound combined, in decimal TB (1 TB = 10¹² bytes).

**Does it shut the machine down?**
No. It only stops the one service you configure; SSH stays up. When
the new month resets usage, the service is started again automatically.

**Why doesn't vnstat match my provider bill?**
vnstat counts from install time, and provider cycles may not be
calendar months. Install early, and pair with a budget alert plus
monthly review ([docs/billing-guardrails.md](docs/billing-guardrails.md)).

**The service stopped and didn't come back?**
Check the last line of `/var/log/traffic-guard.log`. Below the cap,
the next hourly check restarts it; or run
`sudo systemctl start <service>` manually — if still over cap, the
next check will stop it again.

**How do I uninstall?**
`sudo ./scripts/install.sh --uninstall` (keeps the config file).

## Contributing

Issues and PRs welcome — please read
[CONTRIBUTING.md](CONTRIBUTING.md) first. Security reports go through
the private channel in [SECURITY.md](SECURITY.md); community
standards are in [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md).

## Tests

```bash
./tests/run-tests.sh   # mocked vnstat/systemctl, no root needed
```

## License

[MIT](LICENSE)
