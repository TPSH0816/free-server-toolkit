# Changelog

## [0.1.0] - 2026-12-14

### Added
- `traffic-guard.sh`: monthly vnstat traffic cap enforcement with
  configurable limit/service/interface, config file support, `--dry-run`,
  and audit logging. Stops the service at the cap, restarts it next month.
- `budget-check.sh`: read-only monthly usage report with remaining budget
  and linear month-end projection.
- `install.sh`: installs scripts, default config, and hourly cron entry;
  `--uninstall` removes them (keeps config).
- `docs/billing-guardrails.md`: three-layer anti-overbilling method
  (local hard cap + provider budget alert + monthly review/expiry cleanup).
- Mock-based smoke tests (`tests/run-tests.sh`), no root required.
