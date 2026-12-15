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

当前构建从 AppScope/app.json5 读取包名 online.anwaning.privatedocs.native。获准签名时，在华为开发者中心核对 APP ID、Bundle Name 与 Provision Profile，并核对 HAP 包名与工程一致。首发模块选择 phone，平板适配等云真机验证后决定。详见 [平台标识基线](PLATFORM-IDENTIFIERS.md)。

候选构建工具为商业版 HarmonyOS SDK 26.0.1 Release，使用官方 Linux x64 Command Line Tools 26.0.1.450、Hvigor 6.26.22 和 JDK 21。项目使用该版本的工程模型，显式保持兼容版本和目标版本为 5.0.2（API 14）。构建需从官方下载中心核对包的大小、SHA-256 和许可，再在获准的 Linux x64 主机准备工具。下载元数据、运行器容量评估及签名条件见 [HarmonyOS NEXT 专项报告](C3-HARMONY-NEXT.md)。 [官方下载页](https://developer.huawei.com/consumer/cn/download/command-line-tools-for-hmos) · [官方版本配套](https://developer.huawei.com/consumer/cn/doc/harmonyos-releases/deveco-studio-new-features-2601/) · [命令行构建文档](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/ide-command-line-building-app/)

获取 ZIP 后，运行下列只读核验。脚本会比对冻结的 SHA-256，报告压缩包实际字节数、ZIP 成员的未压缩字节数和许可文件候选路径。ZIP 目录给出逻辑体积。加上 --verify-contents 可在本机流式验证各成员的 CRC 和实际解码字节数。获准在 Linux 主机解压后，再用 du 核对落盘体积，并记录构建峰值。

~~~sh
python3 scripts/audit_harmony_cli.py "$OFFICIAL_HARMONY_ZIP" --verify-contents
# These steps run on the approved Linux host in a fresh build directory.
mkdir -p "$HARMONY_BUILD_ROOT/cli"
unzip -q "$OFFICIAL_HARMONY_ZIP" -d "$HARMONY_BUILD_ROOT/cli"
export HARMONY_CLT_HOME="$HARMONY_BUILD_ROOT/cli/command-line-tools"
du -s -B1 "$HARMONY_CLT_HOME"
du -s --apparent-size -B1 "$HARMONY_CLT_HOME"
~~~

Ubuntu 24.04 精简主机应提前准备 `openjdk-21-jdk-headless`、`unzip` 和 `libgl1`。官方资源编译器依赖 `libGL.so.1`。可以在上面的 `unzip` 命令末尾加 `-x 'command-line-tools/emulator/*'` 省略独立模拟器目录。每次解压使用一个新的空目录。

需保留整机内存和磁盘峰值时，将涉及的文件系统传给测量脚本。重复指定同一文件系统时合并，峰值按 1 秒采样。下面的命令覆盖构建。要取得含下载和解压的端到端峰值，用相同的方法包住经确认的下载、解压及构建步骤。有关 GitHub Actions 的空载测量和独立 Linux 方案见 [专项报告](C3-HARMONY-NEXT.md)。

~~~sh
python3 scripts/measure_harmony_resources.py --path "$PWD" --path "$HOME" --path "${TMPDIR:-/tmp}" -- \
  bash scripts/c3-harmony.sh
~~~

在含已固定子模块的干净检出内，使用 Rust 1.96.0 并提前准备 aarch64-unknown-linux-ohos 目标。JDK 与命令行路径由构建机提供。

~~~sh
git submodule update --init --recursive
rustup target add --toolchain 1.96.0 aarch64-unknown-linux-ohos
export RUSTUP_TOOLCHAIN=1.96.0
export JAVA_HOME=/path/to/jdk-21
bash scripts/c3-harmony.sh
~~~

如果构建机已有与固定内核提交对应且经过校验的 OHOS arm64 静态库，可复用该归档。将它放在 `artifacts/ohos/arm64-v8a/libwanning_privatedocs.a`，并把独立保存的可信 SHA-256 作为 `HARMONY_PREBUILT_CORE_SHA256` 传入。脚本校验摘要、架构和所需 C ABI 符号，然后使用该归档链接。输入库的来源和固定内核提交应随构建记录保存。

~~~sh
HARMONY_PREBUILT_CORE_SHA256="$VERIFIED_OHOS_CORE_SHA256" bash scripts/c3-harmony.sh
~~~

脚本仅构建 HarmonyOS。它生成合成资源、核验固定的 Rust AArch64 归档、调用官方 Hvigor 打包，并检查 HAP 的清单、ArkTS 字节码、arm64 原生库及 SHA-256。首次商业版 SDK 构建应保留 ArkTS、CMake 和 Hvigor 日志，确认链接及包路径与工具版本一致。未签名 HAP 供构建验收，云真机测试使用单独批准的调试签名。
