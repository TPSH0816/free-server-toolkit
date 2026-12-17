# free-server-toolkit

免费 / 赠金云服务器防扣费工具集 —— 让免费额度只花在刀刃上，绝不被真实扣款。

[English README](README.en.md)

## 为什么需要它

很多云厂商的免费层 / 赠金计划有一个共同陷阱：**流量超额不自动停机，而是按量计费**。
一台月流量 2 TB 的机器跑满后，超出的部分会直接从赠金、甚至银行卡里扣。
厂商自带的预算告警只是发邮件，不会帮你停服务——等你看到邮件，账单已经产生了。

本工具集在机器本地做硬上限：

- **traffic-guard.sh**：每小时读 vnstat 的当月流量（入站+出站），达到上限自动停掉指定服务；下个月流量归零后自动恢复。低于上限时对服务零影响。
- **budget-check.sh**：只读报告当月用量、剩余额度与月底预测，配合每周巡查。
- **docs/billing-guardrails.md**：防扣费三重盯防方法论（预算告警 + 月度账单核对 + 到期清理）。

## 快速开始

依赖：`vnstat`（≥2.0）、`jq`、systemd。

```bash
sudo apt update && sudo apt install -y vnstat jq
sudo systemctl enable --now vnstat

git clone https://github.com/tpsh0816/free-server-toolkit.git
cd free-server-toolkit
sudo ./scripts/install.sh
```

编辑 `/etc/free-server-toolkit/traffic-guard.conf`：

```ini
# 上限设在套餐额度略下方，留安全边际（如 2 TB 套餐设 1.98 TB）
TG_LIMIT_BYTES=1980000000000
# 达到上限时要停的服务
TG_SERVICE=sing-box
# vnstat 监控的网卡，留空自动取第一个；用 vnstat --iflist 查看
TG_INTERFACE=
```

先 dry-run 验证，再交给 cron 每小时执行（install.sh 已写入 `/etc/cron.d/`）：

```bash
sudo /usr/local/bin/traffic-guard.sh --config /etc/free-server-toolkit/traffic-guard.conf --dry-run
/usr/local/bin/budget-check.sh --limit 1980000000000
```

## 工作原理

1. `vnstat --json m` 取当月 `rx + tx`（多数厂商的流量额度口径就是入+出合计）。
2. 总量 ≥ 上限且服务在运行 → `systemctl stop`；总量 < 上限且服务已停 → `systemctl start`。
3. 每次检查写一行日志到 `/var/log/traffic-guard.log`，可审计。

注意：vnstat 从安装时开始统计，不含安装前的用量——越早装越准。

## 注意事项

- 上限请留边际（额度 2 TB 设 1.98 TB），cron 每小时检查一次，极端情况下一小时内可能多跑一部分流量。
- 本工具只停你指定的服务，不关机；机器本身的固定费用（如按月套餐）仍从赠金扣。
- 预算告警、账单核对、赠金到期清理请配合 [docs/billing-guardrails.md](docs/billing-guardrails.md) 一起做，单靠本地脚本不够。
- 卸载：`sudo ./scripts/install.sh --uninstall`（保留配置）。

## 兼容性

| 环境 | 状态 | 说明 |
|------|------|------|
| Debian 11 / 12 | ✅ 已验证 | 开发与实机环境 |
| Ubuntu 22.04 / 24.04 | ✅ 预期可用 | CI 覆盖 22.04 / latest；依赖相同 |
| 其他 systemd 发行版 | ⚠️ 未验证 | 需 vnstat ≥ 2.0、jq；cron 路径可能不同 |
| 无 systemd（Alpine / OpenRC） | ❌ 不支持 | 服务停启依赖 `systemctl` |
| 容器内 | ❌ 不适用 | 应在宿主机计量流量 |

依赖：`vnstat` ≥ 2.0（JSON 输出）、`jq`、systemd、cron。

## 常见问题

**上限该设多少？**
设在套餐额度略下方留边际：2 TB 套餐设 1.8–1.98 TB。cron 每小时
检查一次，极端情况下一小时内可能多跑一部分；留 10% 边际最稳妥，
且注意厂商口径多为入站+出站合计、按十进制 TB（1 TB = 10¹² 字节）。

**达到上限会关机吗？**
不会。只 `systemctl stop` 你配置的那个服务，机器和 SSH 不受影响；
下个月流量归零后自动 `start` 恢复。

**vnstat 统计和厂商账单对不上？**
vnstat 从安装时开始统计，不含安装前用量；厂商计量周期也可能不是
自然月。越早装越准，并配合预算告警与月度账单核对（见
[docs/billing-guardrails.md](docs/billing-guardrails.md)）。

**服务停了没自动恢复？**
看 `/var/log/traffic-guard.log` 最近一行：低于上限且服务已停时
下一次每小时检查会自动启动；也可手动
`sudo systemctl start <服务名>`，但流量仍超限时下次检查会再停。

**怎么卸载？**
`sudo ./scripts/install.sh --uninstall`，保留配置文件。

## 参与贡献

欢迎 issue 与 PR，请先读 [CONTRIBUTING.md](CONTRIBUTING.md)；
安全问题请走 [SECURITY.md](SECURITY.md) 的私下报告入口；
社区行为准则见 [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md)。

## 测试

```bash
./tests/run-tests.sh   # mock vnstat/systemctl，无需 root
```

## License

[MIT](LICENSE)
