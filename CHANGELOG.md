# Changelog

All notable changes to this project are documented here. The format
is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- `CONTRIBUTING.md`, `CODE_OF_CONDUCT.md` (Contributor Covenant 2.1),
  and `SECURITY.md` with private vulnerability reporting.
- GitHub issue templates (bug report, feature request), PR template,
  and CI workflow running the test suite on Ubuntu 22.04/latest plus
  ShellCheck.
- README compatibility table and FAQ, in Chinese and English.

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
