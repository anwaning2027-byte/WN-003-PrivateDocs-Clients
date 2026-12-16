# WN-003 · C5 变更、回归与发行准备

状态为 `C5_RELEASE_CANDIDATE_PREPARATION`。截至 2026-12-16，本轮完成原稿留存、三端图标资源及商店素材的接线和本机静态回归。Rust 内核固定在 `7c182411c4e09fca2dc3f287ed9d4b3eb638828f`，C ABI 1.0。所有者尚未选定正式版本。本轮登记的源码、应用标识和两份现有调试包使用各自历史版本。

## 变更与实测

- Android 应用清单接入启动图标，增加自适应、传统密度和 Android 13+ 单色资源；HarmonyOS 使用原生 1024 × 1024 分层及单图启动资源；iOS 将不透明 1024 × 1024 AppIcon 加入两个 Xcode 构建配置。 [图标资产与摘要](../shared/branding/README.md)
- 原稿为所有者提供的 1254 × 1254 PNG。独立静态检查验证了资源引用、原稿摘要、PNG 尺寸及透明度、自适应前景约 128 px 最大可见半径和 132 px 的安全圆，桌面图标已按圆形、圆角矩形和 32 px 进行本地预览。HarmonyOS 本地模拟圆形下仍保留关键图形。最终系统桌面显示随更新包进行回归。
- `check_c1.py` 通过 UI 冻结、三端标识、Schema 和桥接核对，及 44 个源文件的通用语法解析。`node --test scripts/check_harmony_host.mjs` 6 项通过。通用语法检查涵盖 ArkUI 的 TypeScript 投影，平台编译器及资源工具仍须运行。
- Rust 1.96.0 在健康 NTFS 上以固定供应链缓存运行离线 `cargo test --workspace --locked --offline --jobs 2`，30 项通过。另执行 3 项资源探针，包括用文档指定的 `K4_PROBE_PAGES=4` 在隔离进程中完成 PDF 探针，输出 8,515,137 字节。五份合成 PDF、三份 JPEG 的独立读回通过，包含页数、方向及位置、ICC、PDF 图像结构和 JPEG 元数据策略。结果只能证明主机内核和文件语义，系统保存、分享和权限交互由客户端真机验证。
- 所有者确认 C4 鸿蒙真机 UI 和交互通过。签名证据、真实会话、缺失项和进一步复测路径见 [C4 验收收口](C4-HARMONYOS-RESULTS.md)。

## 三端发行准备矩阵

| 平台 | 冻结标识和当前版本 | 可用证据 | 候选构建、签名及未完成项 |
| --- | --- | --- | --- |
| Android | `online.anwaning.privatedocs`，0.1.2／3，min API 28，compile／target API 35，arm64-v8a | 所有者在 HarmonyOS 4.2 Android 兼容环境验证过上一版的遮挡移动。C5 调试 APK 已完成官方工具链构建，13 项 JVM 单测、固定测试签名、16 KiB ELF／ZIP 对齐和包内图标读回通过。[Android 构建与验收](C5-ANDROID-DEBUG.md) | 新调试包待真机覆盖安装、启动、桌面图标显示及本地处理复测。正式格式及签名随渠道确定。Google Play 路线需 API 36、AAB、Play App Signing／上传密钥、商店隐私政策及数据安全表；如渠道另有要求，以该渠道为准。 |
| HarmonyOS NEXT | `online.anwaning.privatedocs.native`，APP ID `6917624484363315056`，0.1.0／1，兼容 API 14，手机／arm64-v8a | C4 调试签名及所有者 UI／交互验收已有历史证据。C5 用商业 SDK 26.0.1.130 实际编译 ArkTS、链接 Node-API 并打包新图标，已交付未签名调试 HAP。[鸿蒙构建与验收](C5-HARMONY-DEBUG.md) | 新版调试签名、安装及真机冒烟待验证。上架候选使用 Release `.app`，由所有者决定官方发布签名路线。DevEco 26.0.0 及以后官方上传流程可按 AGC 签名方式重签，相关凭据及上传是后续授权事项。 |
| iOS | `online.anwaning.privatedocs`，0.1.0／1，最低 iOS 17，iPhone | C2 的 Xcode 16.4 对 arm64 模拟器与 iPhoneOS 均已实际编译和链接；C5 AppIcon 及工程生成一致性通过静态检查。 | 保存源码、模拟器包和历史验证日志。签名、真机和发行按所有者要求延期至 2027 年。届时复核 Xcode／SDK、签名身份、隐私清单、数据声明及 AppIcon 产物。 |

调试身份与正式发行身份分别管理。Android 保留历史专用调试签名用于经批准的测试更新。HarmonyOS C4 调试证书及设备绑定资料留在本机受保护目录。正式发布必须在获准环境中核对实际包名、版本、签名身份、授权范围和包摘要，留存验签记录。 [Google Play 目标 API](https://support.google.com/googleplay/android-developer/answer/11926878?hl=en-en) · [Android 16 KiB 支持](https://developer.android.com/guide/practices/page-sizes) · [华为发布签名指引](https://developer.huawei.com/consumer/en/doc/HarmonyOS-Guides/ide-publish-app/) · [Apple 隐私元数据](https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy/)

## 候选构建和验包顺序

1. **Android**　固定审批后的客户端提交和内核提交。先用项目既有 `scripts/c2-android.sh` 在获准环境运行单元测试，生成调试 APK，查 16 KiB、清单和签名指纹并回读图标。确定发行渠道／版本后，继续使用冻结内核归档，按渠道从 `apps/android` 运行 Release `:app:bundleRelease` 或 `:app:assembleRelease`。正式 AAB 用 `jarsigner -verify` 检查，实际分发 APK 用 `apksigner verify --verbose --print-certs` 和 `zipalign -c -P 16 -v 4` 检查。在相应 Android 真机安装来自同一 Release 构建的 APK，复测启动、系统图标、遮挡导出与 PDF。若走 Play，实际分发签名与上传证书分别核对。
2. **HarmonyOS NEXT**　使用已核验的 CLI 26.0.1.450、SDK 26.0.1.130 和对应内核归档，按 `scripts/c3-harmony.sh` 生成 unsigned Debug HAP。核对包内图标文件、Ability 引用和 SHA-256，再在受控本机按 C4 流程绑定现有或新获准的测试设备并签名。确认新版启动及输出实测后，在同一冻结提交构建 Release `.app`（项目级 `assembleApp`、`buildMode=release`）。按账户获准路线验签，与实际供真机安装验证的 HAP 区分；最终分发身份由正式渠道或受控发布流程确认。 [华为命令行构建](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/ide-command-line-building-app/)
3. **iOS**　保留 `scripts/c2-ios.sh`、完整资产目录、Xcode 工程生成器、固定子模块指针和历史无签名产物证据。后续在获准 macOS 重新执行模拟器和 iPhoneOS 构建，再按 2027 年政策审阅签名及发行环境。

## 发布资料及阻塞

1. 确认正式版本和渠道，按渠道核对最小系统支持、构建号递增、隐私声明、数据申报、分类／年龄评级、开发者资质与备案。工信部通知涉及在境内从事互联网信息服务的 APP；本软件的实际适用范围和国内渠道材料由所有者与平台确认。当前华为开发者实名认证已有所有者确认，APP 备案及类别资质状态未核实。 [工信部 APP 备案通知](https://www.miit.gov.cn/zwgk/zcwj/wjfb/tz/art/2023/art_920db564162e4312916a01bed6540ad8.html) · [华为发布资料](https://developer.huawei.com/consumer/cn/doc/app/agc-help-release-app-guide-0000002287176372/) · [Play 数据安全](https://support.google.com/googleplay/android-developer/answer/10144311)
2. 官网隐私声明和项目页可访问，当前仍是开发阶段内容。发布前需由所有者核对最终名称、三端标识、临时文件说明、政策入口和备案适用性。应用内离线文案遵循现有设计基线。 [简介和隐私声明草案](C5-STORE-LISTING.md)
3. Android 已交付含新图标的签名调试包，待真机核对覆盖安装、图标显示和基本离线流程。HarmonyOS 已交付含新图标的未签名 HAP，仍须完成调试签名、验签、安装和真机冒烟。正式截图来自实际运行的新包。
4. C4 的真机隐私输出证据仍应逐项补齐，尤其是遮挡像素、元数据、PDF、批量与取消。主机回归与签名校验各自保留结果。 [设备验收矩阵](C4-HARMONYOS-DEVICE-TEST.md)
5. iOS 有历史编译及链接证据，按 2027 年安排保留签名和实机事项。WN-INFRA-001 在 C5 收口之后单独启动。

## 构建审批申请

| 工作 | 预计时长和支出 | 必要性 |
| --- | --- | --- |
| Android 标准 GitHub Actions 一轮调试编译 | 所有者已批准并确认免费额度或禁止超额付费。获准的一轮已完成，用时 6 分 33 秒。[实际运行](C5-ANDROID-DEBUG.md) | AAPT2 资源打包、测试签名和 APK 图标已核验。真机覆盖安装与正式发版构建待后续验收及发行决策。 |
| HarmonyOS 商业 SDK Linux | 使用所有者提供的独立 Linux 主机。主机自启动至 HAP 和证据包校验约 1 小时 14 分，Hvigor 实际用时 29.190 秒。实例计费以所有者最终停止资源计费的时间为准。[实际构建与占用](C5-HARMONY-DEBUG.md) | 已验证未签名 HAP 及其分层图标资源引用。系统桌面合成效果、正式 Release `.app` 签名及真机冒烟待后续验收。 |

未批准的服务、签名及发布步骤等待所有者决策。 [GitHub 标准运行器费率](https://docs.github.com/en/billing/reference/actions-runner-pricing) · [DigitalOcean 费率](https://www.digitalocean.com/pricing/droplets)
