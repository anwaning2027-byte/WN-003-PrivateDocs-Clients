# WN-003 · C5 HarmonyOS 手机和平板发行候选

2026-12-16，使用商业版 HarmonyOS CLI 26.0.1.450、SDK 26.0.1.130、Hvigor 6.26.22 和 JDK 21，在临时 Ubuntu 24.04.5 x86_64 主机生成两份未签名 Release App Pack。应用标识为 `online.anwaning.privatedocs.native`，APP ID 为 `6917624484363315056`，沿用被冻结的 `0.1.0`／`1`。客户端代码输入为 `3ca0dce962734296c3ed3faebf89ccb24d09b88b`，后续文档基线为 `7eb0a7b76fde442928bd9b24884832da856f629d`。Rust 内核固定 `7c182411c4e09fca2dc3f287ed9d4b3eb638828f`，C ABI 1.0。

## 产物

| 文件 | 字节 | SHA-256 |
| --- | ---: | --- |
| `PrivateDocs-C5-0.1.0-phone-arm64-release-unsigned.app` | 8,166,238 | `1a19dd363bcf7d826d974ff67c6ffbc4d818f4bc0f20db8359424f4fa4f068d2` |
| `PrivateDocs-C5-0.1.0-tablet-arm64-release-unsigned.app` | 8,166,242 | `a74bbb2170bd383dae8e9eb82c63dc8d8dde7ae11f5cd63ee0ecee20a07b84cd` |
| `PrivateDocs-C5-0.1.0-phone-arm64-release-unsigned.hap` | 15,657,345 | `d2fc3c9e7f2b641f50ead8b4341031b389e845ff6bd3e0cc8de5a4005c317227` |
| `PrivateDocs-C5-0.1.0-tablet-arm64-release-unsigned.hap` | 15,657,348 | `e8a82b62232e9dafa193d29157399519895d7817ec1bc6b4d4bfd6b2440ffb63` |
| `harmony-release-evidence.tar.gz` | 7,127 | `8621f3cfe1fa6d3fbc5582fbedcceba46890fa9c9e4710d1ceb8bf6565f3314f` |

服务器校验清单与本机下载文件的 SHA-256 一致。D 盘交付与健康 C 盘独立副本均通过回读。两种 App Pack 的 ZIP CRC、设备范围、包名、版本、Release 标志、HarmonyOS SDK 和嵌入 HAP 均通过核对。两个 HAP 内 27 个成员逐字节相同，变化集中在 `module.json` 和 `pack.info`。两个包均含 ArkTS 字节码、arm64 Node-API 库及链接后的冻结 Rust 内核，未声明应用权限。

## 构建实测与复现

1. 在两份独立干净源码目录固定相同客户端与内核提交。保留原手机模块的 `deviceTypes: ["phone"]`。仅在平板构建目录将模块声明设为 `["tablet"]`，保持应用 ID、版本、签名配置、UI 和业务代码。
2. 校验官方 ZIP SHA-256 `a884ba67162d1678a352fbe4eddb233042953429b5bd93802232e0feeb2022c3` 与 Rust arm64 静态库 SHA-256 `7d59608f66048e159c05f22e96521642f448c6b8ce8d2c46d538ed9e1455aeff`。CLI 解压排除模拟器，配置 `JAVA_HOME`、`DEVECO_SDK_HOME`、`DEVECO_NODE_HOME`，使用商业 SDK。
3. 在两份构建目录分别运行 `python3 scripts/sync_design.py --check --harmony-runtime`、`python3 scripts/check_core_archives.py ohos`，再从 `apps/harmonyos` 运行 `ohpm install --all` 和 `hvigorw --mode project -p product=default -p buildMode=release -p debuggable=false assembleApp --no-daemon`。从 App Pack 中提取单个 Entry HAP，复核清单、权限及 ELF。 [华为命令行 App Pack 构建指引](https://developer.huawei.com/consumer/cn/doc/HarmonyOS-Guides/ide-hvigor-compilation-options-customizing-sample/)
4. 官方 CDN 直下载至校验完成用时 187 秒，解压用时约 97 秒，CLI 占用 8,462,983,168 字节。在 4 vCPU、约 7.75 GiB 内存、无 Swap 的同一台主机以原生并发 2 依次构建。Hvigor 用时手机 25.536 秒，平板 23.850 秒。1 秒采样的构建期间，主机可用内存较开始最多减少约 0.92 GiB 和 0.80 GiB，构建卷可用空间下降约 127 MiB 和 88 MiB。这些是主机和卷的采样变化量。构建完成后卷剩约 150.05 GB。

## 平板安装与发行

旧 C5 HAP 的设备清单仅含 `phone`，此前云平板只返回“应用版本错误”，没有可归因的原始安装错误码。华为支持手机应用在平板兼容模式运行，因此旧包清单不足以独立证明根因。新的平板候选明确声明 `tablet`，供匹配调试 Profile 的云平板复测。云调试使用签名的 HAP；正式发行保留两份未签名 Release App Pack，随后由所有者在 DevEco Studio 的 AppGallery Connect 发布签名流程中处理。 [平板兼容指南](https://developer.huawei.com/consumer/cn/doc/doccenter-multi-device/bpta-pad-guide/) · [云调试应用](https://developer.huawei.com/consumer/cn/doc/app/agc-help-clouddebug-debugapp-0000002289629821/) · [华为发布签名](https://developer.huawei.com/consumer/cn/doc/HarmonyOS-Guides/ide-publish-app/)

平板诊断 HAP 已在本机使用批准的双设备调试 Profile 签名，文件名为 `PrivateDocs-C5-0.1.0-native-tablet-debug-signed.hap`，15,840,210 字节，SHA-256 `14125fed2be2b99594debd7ab1765a31178d05db1dec4b9e8caab5f372bd1543`。官方验签、独立证书链、嵌入 Profile 的完整性，以及 29 个原始 ZIP 成员逐字节复核均通过。C 盘受保护副本及 D 盘 DPAPI 密文可回读。跨系统恢复时可在获准环境用现有独立加密签名档案和未签名 HAP 重新签名。

2026-12-16，所有者确认上述已签平板 HAP 在云平板真机安装并运行无问题。此前的云平板安装阻塞已通过本轮复测。该结论覆盖本次调试签名平板包。商店发布签名仍由 AppGallery Connect 流程处理，Android 与 iOS 本轮无构建或代码变更。
