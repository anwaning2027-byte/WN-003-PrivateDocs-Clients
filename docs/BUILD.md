# C2 三端构建指引

初始化固定内核引用后核对其提交。大工具链、Rust 原生归档、构建缓存和安装包放在 Git 工作树之外或被忽略目录中。Windows 上使用 D 盘执行可迁移的产物和缓存操作；影响读写或完整性的磁盘异常立即停写。

~~~sh
git submodule update --init --recursive
git -C third_party/privatedocs-core rev-parse HEAD
# 7c182411c4e09fca2dc3f287ed9d4b3eb638828f
~~~

## GitHub Actions

从私有仓库手动触发 [C2 native candidates](../.github/workflows/c2-native.yml)，可选择全部、Android 或 iOS。每端单轮最多 30 分钟，无定时或推送触发，无新增仓库秘密，无大型运行器、缓存上传和发布步骤。Rust 1.96.0 从 Rust 官方发行通道获取，Cargo 使用固定内核锁文件。Android 依赖由 Google Maven 和 Maven Central 获取；Gradle 8.10.2 从其官方发行服务器下载并校验 SHA-256。下载 C2 候选产物后校验清单并清理本轮 Actions 产物。

GitHub Free 的每月免费计算用量价值为 12 美元，包含 500 MB Actions 产物存储。标准 Linux 和 macOS 分别按公布的 0.006 和 0.062 美元／分钟折算。两轮各跑两个 30 分钟任务的计算上界为 4.08 美元。所有者已核实本月余量并限制此次使用免费额度。 [GitHub Actions 额度](https://docs.github.com/en/billing/concepts/product-billing/github-actions#included-usage) · [运行器费率](https://docs.github.com/en/billing/reference/actions-runner-pricing)

## Android

标准 Ubuntu 24.04 x64 运行器，JDK 17、Gradle 8.10.2、AGP 8.8.2、SDK 35、Build Tools 35.0.0、NDK 29.0.14206865、CMake 3.31.5。使用运行器预装 Android SDK；脚本在包版本不符合时中止。候选 app 最低 SDK 28，最终发行门槛沿用所有者决议。

在具有相同官方工具链的 Linux 主机运行：

~~~sh
bash scripts/c2-android.sh /path/to/isolated-c2-android
~~~

APK 只打包 arm64-v8a。验证包括调试签名、包名和 ABI、所有原生库的 AArch64 ELF LOAD 对齐、未压缩条目、ZIP 16 KiB 对齐和样本及许可资源。脚本输出 SHA256SUMS。Android 测试交付工作流从私有仓库授权的 Secret 读取专用测试证书，用于后续测试 APK 的覆盖安装。临时运行器只保留构建期间所需的密钥文件，交付只包含已签名 APK。首次从原临时证书安装的 0.1.0 切换至 0.1.1 时须先卸载旧版。部署验收须在设备上实际安装及启动，若设备支持 16 KiB 则用 adb shell getconf PAGE_SIZE 记录实际模式。刚构建的 APK 或静态对齐都无法给出设备运行结论。 [Ubuntu 24.04 运行器](https://github.com/actions/runner-images/blob/main/images/ubuntu/Ubuntu2404-Readme.md) · [Android 16 KiB 页面规范](https://developer.android.com/guide/practices/page-sizes)

## iOS

标准 macOS 15 arm64 运行器，Xcode 16.4。可手动选择标准 macos-15-intel，从 Intel 主机交叉构建 arm64 目标。使用其预装的 iOS 18.5 SDK。候选部署目标 iOS 17，最终发行门槛沿用所有者决议。脚本构建 AArch64 Apple 模拟器目标和 iPhoneOS 目标，调用 xcodebuild 编译 SwiftUI 和共用 C 桥、链接实际 Rust 归档、检查 Mach-O 平台和 ABI 符号。均禁用正式代码签名。只提取模拟器候选，设备二进制作为无签名链接验证记录。

~~~sh
export DEVELOPER_DIR=/Applications/Xcode_16.4.app/Contents/Developer
bash scripts/c2-ios.sh /path/to/isolated-c2-ios
~~~

Apple Silicon Mac 若已有相符模拟器，可解包后使用 xcrun simctl install 安装到已启动的模拟器，再为 online.anwaning.privatedocs 运行 simctl launch。设备安装需所有者批准的开发签名配置及设备。 [macOS 15 arm64 运行器与 Xcode 清单](https://github.com/actions/runner-images/blob/main/images/macos/macos-15-arm64-Readme.md)

## HarmonyOS NEXT

当前构建从 AppScope/app.json5 读取候选包名 online.anwaning.privatedocs.native。获准签名时，以华为开发者中心最终注册成功的标识配置 Provision Profile，并核对 HAP 包名与工程一致。首发模块选择 phone；平板适配等云真机验证后决定。详见 [平台标识基线](PLATFORM-IDENTIFIERS.md)。

目标为商业版 HarmonyOS SDK，现有工程声明兼容 5.0.2（API 14）。通过华为 Download Center 获取能够提供 HarmonyOS ArkTS、Native、PDFKit 与 ShareKit 的官方工具和校验值。选择与所用 DevEco/Hvigor 版本匹配的 Command Line Tools，使用已经获准的独立构建主机。已有工具链中确认 SDK 版本和 Java、Node.js、ohpm、Hvigor、Native Sysroot 与 arm64-v8a 配置，然后生成合成资源、构建固定 Rust 目标、运行 HAP 构建：

~~~sh
python3 scripts/sync_design.py --harmony-runtime
python3 scripts/build_core.py ohos
cd apps/harmonyos
ohpm install --all
hvigorw --mode module -p product=default -p module=entry@default -p buildMode=debug assembleHap --no-daemon
~~~

记录 ArkTS/ArkUI 编译、Node-API 与 Rust 库链接、HAP 包生成及签名状态，并分开记录设备安装。仓库自带构建配置，商业 SDK、官方 DevEco/Hvigor 环境和必要授权均由构建主机提供。标准 GitHub 运行器没有预装该商业 SDK。本阶段没有授权把 SDK、开发者账号、签名证书或私钥放入仓库或 Actions。 [华为官方命令行构建指引](https://developer.huawei.com/consumer/en/doc/harmonyos-guides/ide-command-line-building-app/) · [HarmonyOS 5.0.2 SDK 版本说明](https://developer.huawei.com/consumer/en/doc/atomic-releases/atomic-releasenotes-502/)
