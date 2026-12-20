# WN-003 C7 HarmonyOS 发行收尾报告

**状态：`CANDIDATE_ARCHIVED`；GitHub 下载恢复验证 `BLOCKED`。**

## 阶段结果

| 项目 | 状态 | 证据/说明 |
| --- | --- | --- |
| 产品源码基线 | PASS | 构建输入为 `3e19643f95802d4c5e04c0838462d9c49b9f98b6`；Rust 子模块 `7c182411c4e09fca2dc3f287ed9d4b3eb638828f`。 |
| 构建与版本 | PASS（既有证据复核） | 无重新构建；0.1.1 / versionCode 2；build.exit 为 0；Hvigor 6.26.22；构建元数据记录 CLI ZIP 与 Rust 归档 SHA。 |
| 正式签名 | PASS（只读复核） | 手机/平板包 SHA 与本机清单一致；Huawei verify-app 和 Profile/证书指纹读回匹配。未重签。签名器曾提示 outproof/codesign block 警告，尽管 verify-app 返回成功；继续以华为市场审核结果为准。 |
| App Pack 静态结构 | PASS（只读复核） | 两包 versionName 0.1.1、versionCode 2、正确 Bundle/deviceType、Release、零 requestPermissions、ArkTS、arm64-v8a 与 ZIP CRC。 |
| 真机验收 | PASS（所有者报告） | 所有者确认手机、平板完整 P0 矩阵通过；不重复人工测试。设备型号、HarmonyOS 版本、逐项截图/日志未提供。 |
| AppGallery Connect | PENDING | 手机已通过预审、提交应用市场，当前“等待审核”；不等于审核通过或已上架。平板市场提交状态未知。 |
| 发行脚本修复 | PASS（静态/预览） | PowerShell 7 明确约束、SSH 主机固定、ssh/scp/sftp 端口参数分别处理、C ABI 子模块归档、CLI 嵌套目录检查、Bash set-u 变量修复、SFTP partial 续传、已有 Release/tag 固定与安全恢复。未重新跑云构建、签名或真机测试。 |
| 私有源码同步 | PASS | 私有仓库 `anwaning2027-byte/WN-003-PrivateDocs-Clients`，main 回读与本机一致。 |
| 私有发行归档 | PASS | 私有 Release `wn003-harmonyos-0.1.1-build2`，tag 指向产品源码提交 `3e19643f95802d4c5e04c0838462d9c49b9f98b6`；12 项附件已上传。GitHub 不接受 `.app` 后缀，两个 App Pack 以 `.app.zip` 名称保存原始字节，未重新压缩；去除末尾 `.zip` 即恢复原 `.app`。 |
| GitHub 服务端 SHA-256 | PASS | GitHub Release API 为每项附件提供 SHA-256；12 项服务端 digest 与本地文件逐项一致（见下表）。此结果不是下载恢复验证。 |
| GitHub 下载恢复 | BLOCKED | `gh release download` 在 GitHub Release 资产 CDN 卡住；直接 API 读回也遇到 TLS 握手超时。未取得完整本地下载副本，故没有宣称恢复通过。仅尝试有限路径，没有无限重试。 |
| C5 旧包删除 | PENDING | 六个旧包、64,008,978 字节已逐项预览并生成清单；本轮未删除，等待所有者审阅确认。 |
| 临时文件清理 | PENDING | 三个 `.partial` 残留已逐项记录；不完整构建归档 partial 保留作为证据。未删除文件。 |
| 云端目录清理/服务器销毁 | PENDING | 07 脚本只做了进程/路径状态检查，未删除远端目录或销毁 Droplet。因完整合并源码 tar 未回传且 GitHub 下载恢复未完成，保留云端 RunId 数据。 |

## 本机正式签名包

| 设备 | 字节 | SHA-256 |
| --- | ---: | --- |
| phone | 8,183,205 | `b935d48592d4ae72b45955cbf9517854eb0cbaad0de22e1b993136b542c0dc16` |
| tablet | 8,183,206 | `6b7eb6ea40687fd6cea5a962dca6bcc5862cd3a217e93df49436592e07f000cb` |

## GitHub Release 远端摘要与本机比对

| 附件 | 字节 | GitHub SHA-256 = 本机 SHA-256 | 比对 |
| --- | ---: | --- | --- |
| `BUILD-METADATA.txt` | 276 | `b193126a496719adbecbebeec9cbb90b9e557ce1bf0cffc8a4c54cfa46965a2b` | PASS |
| `build.exit` | 12 | `bde294368bfed77c2cddf8cec271d398aee9cdbab3b26e1059281bd33adb0120` | PASS |
| `build.log` | 48276 | `25b5fd9e857df9167e1878dab98ba6e8134d76bd4bfc3554e59d16c173410380` | PASS |
| `C7-DEVICE-ACCEPTANCE.md` | 1621 | `6968b410e2003604cfd2e20d4c8eca9caa0c0e32661e57570608c4f841cfe42f` | PASS |
| `C7-PRIVATE-ARCHIVE-SHA256SUMS.txt` | 233 | `50cf20cc8be06c20e2b680d88998fca2476c8205ffa8909a043f5ffcf8f89a48` | PASS |
| `C7-PROVENANCE.md` | 2829 | `f691dca325e0a924216c6290c30510f27edcfa34f8b0ead249461e0349fc39e4` | PASS |
| `hvigor-version.txt` | 8 | `228695d53cff318f15da8ded5c3f5ea45df0cda05117ad12f08dbda5afe76db1` | PASS |
| `PrivateDocs-0.1.1-phone-arm64-release-signed.app.zip` | 8183205 | `b935d48592d4ae72b45955cbf9517854eb0cbaad0de22e1b993136b542c0dc16` | PASS |
| `PrivateDocs-0.1.1-tablet-arm64-release-signed.app.zip` | 8183206 | `6b7eb6ea40687fd6cea5a962dca6bcc5862cd3a217e93df49436592e07f000cb` | PASS |
| `SHA256SUMS.txt` | 643 | `0581de564dc260591f5880201a2b8e983434d3e203210c4cdd73616be3711338` | PASS |
| `SIGNED-SHA256SUMS.txt` | 381 | `02e2486ce11814296d3a2aabbc4e9176fed96f7892a3ba9346050f6db0f03f94` | PASS |
| `SIGNING-ACCEPTANCE.md` | 1058 | `91586ed8bc0d67f89bd2915786a46b12bac40572eec6e790486760ef766b26f0` | PASS |

## 关键提交

- 产品构建源码：3e19643f95802d4c5e04c0838462d9c49b9f98b6。
- C7 收尾与脚本修复已分别提交至私有仓库；最终仓库提交会在本报告对应 Git 记录中可查。
- Release tag：wn003-harmonyos-0.1.1-build2。

## 待办门禁

1. 网络恢复后，从私有 Release 下载全部附件，去除两份 .app.zip 末尾 .zip，逐项重算 SHA-256；在此之前不得清理 C5 回滚包、传输 partial 或云端构建目录。
2. 所有者审阅 docs/C7-CLEANUP-WHITELIST.md 后，另行明确授权是否删除六个 C5 包。
3. 华为市场状态更新后，再补记手机审核结果；平板市场状态由所有者确认。
4. 云端目录清理和 Droplet 销毁由所有者最终决定。

## 最终补充状态（2026-12-19）

- 本轮按授权尝试从私有 Release 下载 12 项附件；GitHub Release 资产 CDN 持续超时，达到本轮有限重试上限后停止。API 公布的 12 项 SHA-256 仍与现有本机归档文件摘要一致，但没有完成本轮 12 项远端下载回读，不能将其称为恢复验证通过。
- 云端完整合并构建输入归档已有远端 SHA-256 记录：`9ca52246321049060c5baea5dc3b3a1e3dfe4b513d092628eb48f4023209800a`。本机仅有 12,020,736 字节的 `.partial`，与完整归档的约 18,149,611 字节不符且未通过哈希验证；它不是恢复副本。云端 RunId 目录及服务器必须继续保留。远端归档存在及摘要依据既有服务器侧校验记录；本轮网络阻塞，未完成再次下载恢复验证。
- 华为云 Mate X7 测试反馈：折叠屏 UI 连续性存在问题，列为待解决事项；未掌握可复现步骤及具体页面，本轮不修复、不修改已经提交审核的 0.1.1 安装包。
- C7 手机/平板正式签名包及签名资产继续保留；C5 历史包未删除，云服务器未销毁。

## 归档恢复与遗失证据处置（2026-12-20）

- 所有者确认：云服务器中未回传的历史构建证据已永久遗失，并接受为 C7 已知归档例外；不伪造、补写或用新生成文件替代。
- 明确确认遗失的原始文件为完整合并构建输入 `source-with-core.tar.gz` 及其原始云端快照。既有元数据所记原始 SHA-256：`9ca52246321049060c5baea5dc3b3a1e3dfe4b513d092628eb48f4023209800a`；本机仅有 12,020,736 字节的不完整归档，不能恢复原始文件。未获得其他遗失文件名清单，不臆造文件名或数量。
- 已保留的证据包括固定源码提交、Rust 子模块提交、两份本机正式签名 App Pack、Release 的构建日志/状态/元数据、签名验收材料及既有 SHA-256 记录。原始云端输入快照及其完整环境复现能力不可恢复；这些现存材料不替代已遗失原件。
- 通过 GitHub REST API 对 12 项 Release 附件进行一次单请求式回读：10 项非 App Pack 附件完整下载且 SHA-256 均与 GitHub digest 及既有本机摘要匹配（包含两份校验清单、构建日志和签名验收记录）。手机、平板两份 App Pack 均未在限时请求内完整下载；各自留下不完整 `.partial`，故远端签名包恢复验证未通过。TLS 校验未关闭，无无限重试。
- 本机正式签名 App Pack 仍保留，SHA-256 分别为 phone `b935d48592d4ae72b45955cbf9517854eb0cbaad0de22e1b993136b542c0dc16`、tablet `6b7eb6ea40687fd6cea5a962dca6bcc5862cd3a217e93df49436592e07f000cb`。
- 后续构建条件只读检查：产品提交及固定 Rust 子模块在本机源码仓库中，C ABI 头文件存在；Rust 预编译静态库未作为仓库文件存在，须未来由固定 Rust 源码和工具链生成，未在本轮构建。既有脚本修复已随源码仓库同步。
- Mate X7 折叠屏开合时 UI 连续性问题继续列为待解决，不修复、不启动 0.1.2、不改变审核状态。C5 包和临时文件清理仍待单独白名单及所有者确认；服务器未销毁。

**最终状态：`C7_ARCHIVE_RESTORE_BLOCKED`**。历史构建证据永久遗失已获所有者接受，不单独阻塞；阻塞项是两份正式签名 App Pack 尚未完成 GitHub 远端实际下载恢复核验。
