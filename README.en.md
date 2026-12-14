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

## Tests

```bash
./tests/run-tests.sh   # mocked vnstat/systemctl, no root needed
```

## License

[MIT](LICENSE)
