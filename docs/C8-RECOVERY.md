# C8 发行恢复记录 · 2026-12-21

基线 main 0cc2bf3630bab50ca450b964abab1118e8fef166，内核 7c182411c4e09fca2dc3f287ed9d4b3eb638828f。C7 手机正式审核未通过，两个已签名旧包与记录哈希相符。旧云输入丢失例外不变。
所有者确认最高 2，本次 0.1.2 / 3。所有者确认客户端仓库保持 Public，仅公开经审查允许再分发的 C8 材料，资产库不变。禁止自动提审、销毁服务器。
已比对主机指纹和实例编号。Ubuntu 24.04 x86_64，4 核，7.8 GiB，JDK 21；华为 26.0.1.450 ZIP a884ba67162d1678a352fbe4eddb233042953429b5bd93802232e0feeb2022c3 已在服务器验证解包。运行根 /opt/wanning/wn003-harmony-c8/runs/C8-20261221-01。本机 Wanning/HarmonyOS/WN-003/Release/Provenance/C8-20261221-01。
当前处理隐私拒绝、选中态、折叠和悬停连续性。托管建议暂不接入。后续按本记录末尾恢复，不复用 C7 配置。尚无 C8 真机结论。

### 首轮工程验证
144fd288196115510f29a696d85bcb5d9acb7632 两端构建成功，01 目录内输入 57d9954088780a3bd1dde5661aafc61625cdc1735147b5d42eda116ae7994b76，本机完整、与云端清单相符。03 已修复校验脚本路径。发现 Windows tar 对非构建必需中文文件名转码，收窄导出到实际使用的构建脚本，补充随包第三方许可。第一轮不签名。
最终候选改用 C8-20261221-02，根目录同上。保留 01，不互相覆盖。固定 Rust 工作区 30 项通过、3 项独立资源探针默认忽略。Python 独立读回 K2、K3、K4 成功。手机、平板、折叠屏仍待实测。

### C8 已签名候选
实际产品提交 a05dbf0b81183daf61b7eb47a77db7a39a03c970。第二次独立构建、10 项云端摘要与本机核验、两份正式签名、华为验签、HAP 静态检查均通过。详见 [C8 报告](C8-REPORT.md)。本机 Release/Signed/C8-0.1.2-3，Release/Unsigned/C8-20261221-02，Release/Provenance/C8-20261221-02/inputs。Linux 环境未销毁，未提交市场。公开附件 16 项已备妥，签名包及全量输入摘要见 C8-REPORT。GitHub 是否完全回读以文末记录为准。

### 归档实测与恢复节点

**C8_PARTIAL**。GitHub 已核对 main 的测试与归档提交 `835e3169207a3912aac92d11d97879d07f5361d2`。[公开预发行](https://github.com/anwaning2027-byte/WN-003-PrivateDocs-Clients/releases/tag/wn003-harmonyos-0.1.2-build3) 的标签指向产品提交 `a05dbf0b81183daf61b7eb47a77db7a39a03c970`。首次创建草稿后未立即读到目标，停止上传并复查了同一草稿，未覆盖附件或移动标签。

- 云端 `/opt/wanning/wn003-harmony-c8/runs/C8-20261221-02` 构建退出 0，10 项原件复查相符。主副本根目录为 Windows 用户文档下 `Wanning/HarmonyOS/WN-003/Release`。完整原始日志及两份未签名包在 `Unsigned/C8-20261221-02`，正式签名包在 `Signed/C8-0.1.2-3`，输入和归档记录在 `Provenance/C8-20261221-02`。保留原件，不再依赖服务器，可由所有者自行销毁专用实例。未代为操作。
- 16 项共 33,242,565 字节，GitHub 服务端摘要、实际 HTTPS 下载至 `readback`、本机 `public` 与第二物理卷副本均逐项相符，摘要存于 `verified.json`。异常卷仅作额外副本。恢复的两个 APP 与 Windows 正式验签原件逐字节摘要相同，复查 ZIP、HAP、版本、设备、权限及原生库通过。完整合并输入读回 172 个文件，含 68 个固定子模块文件，复核静态库与独立头文件内容通过。
- `SHA256SUMS.txt` 自身 SHA-256 为 `d12e747482346d1a26be7196ecb6ed62cb24956d2e8fff4b89cb9765e6cb6245`，其余 15 项见该清单。独立 ABI 包为 `8bb5edef83cac9e16b98c56c877da6aa789318480c530c294c12030537027a9b`。原始日志仅本机保存，公开的是脱敏版，不能替代原日志验证云端原始清单。无商业 SDK、私钥或独立 Profile 附件。
- 当前只需按 [报告](C8-REPORT.md) 完成真机复测，等待所有者决定提审。无需重建、重新签名或重新发布。华为审核通过与否须另行记录。

### 恢复附件和复用流程

在空目录用 GitHub CLI 下载原有预发行，再用 PowerShell 7 验证。APP 附件只增加文件名后缀，验证后去掉最后一个 `.zip`，勿解压或重打包。市场包不能代替设备安装测试。

```powershell
gh release download wn003-harmonyos-0.1.2-build3 -R anwaning2027-byte/WN-003-PrivateDocs-Clients
if ($LASTEXITCODE -or (Get-FileHash ./SHA256SUMS.txt).Hash -ne 'd12e747482346d1a26be7196ecb6ed62cb24956d2e8fff4b89cb9765e6cb6245') { throw '下载或总清单不符' }
$rows = Get-Content ./SHA256SUMS.txt
if ($rows.Count -ne 15) { throw '清单数量不符' }
foreach ($line in $rows) {
  $hash,$name = $line -split '  ',2
  if ((Get-FileHash -LiteralPath $name -ErrorAction Stop).Hash -ne $hash) { throw $name }
}
```

需要重新搭建时使用独立目录。旧运行目录不可复写。以下仅说明已走通的流程，重建不替代原始证据。

1. Windows 使用 Git for Windows、系统 tar、PowerShell 7、Python、Java 21 和本机正式签名工具。另建干净工作树固定到上述产品提交，执行 `git submodule update --init --recursive`。将 `scripts/harmony-release/config.example.json` 复制至仓库外，填实际绝对路径、完整提交、独立核对的主机指纹、新 RunId 和全新输出目录。静态库可从已验收合并输入的 `artifacts/ohos/arm64-v8a` 取出并核对报告摘要。
2. 使用获准的 Ubuntu 24.04 x86_64 环境，准备 JDK 21、Python 3、curl、unzip 和 libGL.so.1。优先复用已校验的官方 ZIP。首次下载仅通过服务器受保护的配置文件提供华为授权链接，权限 600。产品工作树根下运行 `pwsh -File ./scripts/harmony-release/01-云端准备.ps1 -ConfigPath $config`，其中 $config 为配置文件绝对路径。主机指纹或输入摘要不符立即停止。
3. 通过已固定主机身份的 SSH 进入新 RunId 目录，运行 `bash launch.sh`。进度见 `logs/build.log`，验收要求 `cat logs/build.exit` 为 exit_code=0 且 `sha256sum -c output/SHA256SUMS.txt` 全部匹配。云端仅接收构建输入。
4. 在包含 835e316 修正的客户端工作树运行 `pwsh -File ./scripts/harmony-release/03-产物回传.ps1 -ConfigPath $config`。沿用同一配置和 01 的 known_hosts，单项最多三次、每次四分钟，摘要通过后才转正。若存在历史冲突，停止并保留现场。
5. 仅在另获签名授权时使用同一修正版的 `pwsh -File ./scripts/harmony-release/04-正式签名与验收.ps1 -ConfigPath $config`，本机隐藏输入。不要调用产品标签中的旧 04。C8 原现场可使用 `python -X utf8 scripts/harmony-release/c8_archive.py $config --readback` 复核，该脚本绑定本次精确归档与哈希，不用于新版本。不要对 C8 运行历史 05、06、07。
