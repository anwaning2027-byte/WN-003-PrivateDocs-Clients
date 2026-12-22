# 隐私文档 0.1.3（4）· C9 构建包

在 Windows PowerShell 7 运行。需要 Python 3.12+、Git for Windows 的 OpenSSH 及已有 Wanning 本机发行工具与签名资产。无需克隆仓库或本地安装 SDK。不要用资源管理器直接在 ZIP 内运行。先与交付报告对照 ZIP SHA-256，使用短路径解压。若已解压，从 Set-Location 开始。

```powershell
$zip = "$HOME\Documents\Codex\2026-12-14\bu\work\C9\WN-003-C9-BUILD-KIT.zip"
Get-FileHash $zip
Expand-Archive -LiteralPath $zip -DestinationPath "$HOME\C9"
Set-Location "$HOME\C9\WN-003-C9-BUILD-KIT"
pwsh -File ./windows/01-upload.ps1 -CheckOnly
if (!(Test-Path ./CONFIG.json)) { Copy-Item ./CONFIG.example.json ./CONFIG.json }
notepad.exe ./CONFIG.json
```

先确认开发者中心没有使用过构建号 4。自行创建专用 Ubuntu 24.04 x86_64 主机，沿用 4 vCPU、8 GB、160 GB 磁盘和已登记 SSH 公钥。使用 Ubuntu 常规镜像，需 Python 3.12、flock、apt 和 HTTPS 出网。不要上传 SSH 私钥。在服务商 Web Console 执行

```bash
ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
```

在 CONFIG.json 填 ServerAddress（IPv4 或域名）及 HostKeyFingerprint（完整 SHA256:…，不带主机名）。核对端口、用户、SSH 路径、Java、工具及签名路径。默认 root，其他用户需 sudo -n。保留已有密钥别名、证书指纹和两个提交。新任务用新的 RunId，续传沿用原值。配置不含口令或下载链接。不要把 CONFIG.json、runs 或整个解压目录提交到 Git。

## 执行

逐条运行，出错停在当前步骤。首次运行 02 时从[华为官方下载中心](https://developer.huawei.com/consumer/cn/download/command-line-tools-for-hmos)取得 Linux x64 26.0.1.450 的有效直链，确认许可后只在隐藏提示中粘贴原始 URL。沿用 C8 所有者提供的官网 SHA-256 a884ba67162d1678a352fbe4eddb233042953429b5bd93802232e0feeb2022c3。密码只在本机华为签名工具的隐藏交互提示中输入。

```powershell
pwsh -File ./windows/01-upload.ps1
pwsh -File ./windows/02-build.ps1
pwsh -File ./windows/03-download.ps1
pwsh -File ./windows/04-sign.ps1
pwsh -File ./windows/05-verify.ps1
```

1. 01 主机指纹不符立即停下。上传白名单仅有源码、清单和 Linux 脚本。成功显示上传及远端核验通过。
2. 02 自动初始化官方 SDK、JDK 21、Node 24.14.1、ohpm 26.0.1.220 和 Hvigor 6.26.22，依次构建手机、平板并自动回传。手机已成功而平板失败时，同一 RunId 重跑 02，校验后跳过手机。连接中断后再次执行 02 接续，不重复启动已有任务。约 50 分钟后本地监控自动结束，远程任务独立运行。若失败，在服务器控制台查看下方日志。不要开启 shell 跟踪。
3. 03 也可单独续传，已有相同文件只核验。4 MiB 分段，单次 SSH 超时 150 秒，网络失败最多三次尝试。若中断，保留 .part 后重试。遇到哈希冲突先隔离冲突文件再核对，禁止覆盖。只有出现“完整回传、解包、双端结构及哈希通过”且确认本地留存后，服务器才具备退役条件。由所有者在控制台核对专用实例后销毁，不要只关机。
4. 04 仅本机签署，复用 C8 身份。05 仅复验。签名失败时检查证书有效期、Profile 及口令，重跑 04 不覆盖已存在的包。异常包单独保留排查。签名通过不等于审核通过。

```bash
cd /opt/wanning/wn003-c9/C9-013-04-01
tail -n 40 output/build.log
cat output/build.exit
```

默认本机 runs/C9-013-04-01/ 中 output 有未签名 APP、日志和退出码，sources 有实际回传的完整输入。Signed 有 SIGNED-SHA256SUMS.txt、验签报告及下列文件。LocalVerify 仅限本机保管。

- 手机版 PrivateDocs-0.1.3-phone-arm64-release-signed.app
- 平板版 PrivateDocs-0.1.3-tablet-arm64-release-signed.app

真机通过后按设备选择正式签名包。脚本不会提交审核、销毁实例或删除历史版本。后续归档 tag 指向产品提交，公开前独立核查再分发许可和敏感信息，正式签名包优先本机保留。见 docs/RECOVERY.md。
