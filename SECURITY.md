# Security Policy

## Supported versions

| Version | Supported |
|---------|-----------|
| 0.1.x   | ✅        |

Only the latest release receives security fixes. This is a small
shell-script toolkit; please upgrade before reporting.

## Reporting a vulnerability

Please **do not** open a public issue for security problems.

Use GitHub's private vulnerability reporting instead:
**Security → Report a vulnerability** on this repository
(https://github.com/TPSH0816/free-server-toolkit/security/advisories/new).

If private reporting is unavailable, open an issue titled
"security contact request" with no technical details, and the
maintainer will arrange a private channel.

Please include:

- What the issue is and which script/config it affects
- Steps to reproduce (a mocked test case is ideal)
- The impact — especially anything that could bypass the traffic cap
  or stop/start a service that was not configured

## Scope notes

These scripts run as root via cron and call `systemctl stop/start`
on the single service named in the config. Anything that lets an
unprivileged user influence that service name, the limit, or the
log path is in scope. The config file itself is root-owned by
design; protecting it is the operator's responsibility.

## 安全策略（中文）

发现安全问题请勿公开提 issue，使用仓库 Security 页的私下报告
入口。尤其欢迎报告任何能绕过流量上限、或停启未配置服务的
问题。仅最新版本接受安全修复。
