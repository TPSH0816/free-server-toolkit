# Contributing

Thanks for helping improve free-server-toolkit. This is a small,
safety-focused project: changes should keep the tools predictable,
auditable, and safe to run unattended on a free-tier server.

## Ground rules

- **Never weaken the hard cap.** Any change that could let traffic run
  past the configured limit needs a test proving it cannot.
- **No surprises.** Scripts must not phone home, install extra
  packages, or touch services other than the one configured.
- **Shellcheck-clean.** Keep scripts POSIX-friendly bash, quote
  variables, and run `bash -n` before submitting.

## Development

```bash
git clone https://github.com/TPSH0816/free-server-toolkit.git
cd free-server-toolkit
./tests/run-tests.sh   # mocked vnstat/systemctl, no root needed
```

Add a test in `tests/run-tests.sh` for every behavior change. Tests
must pass without root, network, or a real systemd.

## Pull requests

1. Fork and branch from `main`.
2. Keep each PR to one logical change; explain the billing-safety
   impact in the description.
3. Update `README.md` **and** `README.en.md` together when behavior
   or configuration changes, and add a `CHANGELOG.md` entry under
   "Unreleased".
4. CI (`.github/workflows/ci.yml`) must be green.

## Issues

Use the issue templates. For bugs, include your distro, vnstat
version, the relevant config (redact anything private), and the
matching lines from `/var/log/traffic-guard.log`.

## 贡献指南（中文）

欢迎参与。原则：不削弱流量硬上限、不引入意外行为（不联网回传、
不动配置之外的服务）、脚本保持 shellcheck 干净。改行为请同步
更新中英文 README 与 CHANGELOG，并为改动加测试
（`./tests/run-tests.sh`，无需 root）。报 bug 请用 issue 模板，
附发行版、vnstat 版本、相关配置（脱敏）与日志片段。
