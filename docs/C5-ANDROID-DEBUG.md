# WN-003 · C5 Android 调试候选包

2026 年 12 月 16 日，所有者批准使用 GitHub Actions 免费额度执行一轮 Android 调试构建。输入为客户端 `3ca0dce962734296c3ed3faebf89ccb24d09b88b` 及固定内核 `7c182411c4e09fca2dc3f287ed9d4b3eb638828f`。`c2-native.yml` 使用 `platform=android`，第 1 次尝试成功，iOS 作业跳过。标准 Ubuntu 作业用时 6 分 33 秒，设有 30 分钟超时。按公开费率折算约 0.04 美元，该数字为算力估算。 [实际运行](https://github.com/anwaning2027-byte/WN-003-PrivateDocs-Clients/actions/runs/49699989047)

| 检查 | 结果 |
| --- | --- |
| 构建与测试 | Rust 1.96.0、JDK 17.0.21.1、Gradle 8.10.2、Android SDK／Build Tools 35、NDK 29.0.14206865、CMake 3.31.5。Compose 编译、Rust 原生链接和 APK 打包通过。13 项 JVM 单测通过。仪器测试 APK 已编译，设备测试待执行。 |
| 包身份 | `online.anwaning.privatedocs`，`0.1.2`／`3`，最低 API 28，目标 API 35，仅 `arm64-v8a`。保留测试候选版本号。 |
| 图标 | Windows 独立读回实际 APK 的编译清单和资源表。应用图标指向五个密度的传统图标、自适应前景与背景，以及 Android 13 起的单色层。所有已打包 PNG 可见像素与构建输入一致。桌面视觉效果待设备检查。 |
| 签名 | 官方 `apksigner` 验证 APK Signature Scheme v2；本机从 APK 独立提取证书并与旧版调试 APK 比对，证书 SHA-256 均为 `87d12a5a5c5d70d927f2758d2685f30d72e2275e510c0c83bc6cb4e55065d62c`。 |
| 16 KiB | 官方 `zipalign -c -P 16 -v 4` 通过。本机复验两份 ARM64 ELF 的全部 LOAD 段为 16 KiB 对齐，ZIP 内的原生库未压缩且数据偏移为 16 KiB 的整数倍。 |
| 文件校验 | APK 名为 `PrivateDocs-debug-arm64-v8a.apk`，共 36,954,985 字节。下载后 ZIP CRC 通过，SHA-256 为 `8db7ea016d532f4e7cd12546eefce17e54c32e24c6a605b2ae13990de5302de9`。 |

覆盖安装验收以已使用同一测试证书的 0.1.2 为起点，检查系统是否接受更新、圆形或圆角桌面图标、启动、合成图片导入及不透明遮挡导出。支持主题图标的 Android 13+ 桌面另测单色模式。历史 HarmonyOS 4.2 安卓兼容环境的 C3 结果记录原候选的验收状态，新包的设备检查与正式发行签名仍待完成。

复现时检出上述客户端提交及其固定子模块，在获准的标准 Ubuntu 运行器选择 `c2-native.yml` 的 `android`，或在等效工具链执行 [Android 构建指引](BUILD.md#android)。签名与 16 KiB 校验由 `scripts/c2-android.sh` 执行，测试签名继续由既有授权配置提供。
