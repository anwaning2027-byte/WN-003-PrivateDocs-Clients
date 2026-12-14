# 三端构建指引

先执行 `git submodule update --init --recursive`。脚本核验固定内核提交。构建在各自具备官方 SDK 的机器进行，源码仓库不包含 SDK、Rust 静态库、签名或安装包。Windows 上的静态检查不能验证这些工程可链接。

## iOS

候选工程用 Xcode 16、iOS 17 作为首次构建条件，非发行最低版本决议。在 macOS 的既有 Xcode 环境，以固定 Rust 工具链准备 Apple device/sim 目标，运行 `python3 scripts/build_core.py ios`。再运行：

```
xcodebuild -project apps/ios/PrivateDocs.xcodeproj -target PrivateDocs -sdk iphonesimulator -configuration Debug CODE_SIGNING_ALLOWED=NO
```

真机须用所有者授权的签名配置另行验收。Xcode 源文件清单可由 `python3 scripts/xcode_project.py --check` 校验。构建缓存和中间文件可设置独立输出目录。

## Android

候选环境为 JDK 17、Gradle 8.10.2、Android SDK 35、NDK 27.2.12479018 和 CMake 3.22.1。已有工具链中运行 `py scripts/build_core.py android` 后，从 apps/android 运行 `gradle :app:assembleDebug`。默认 AArch64。系统选择器、Storage Access Framework、FileProvider、PdfRenderer 均需真机验证。暂未冻结最终 minSdk。

## HarmonyOS NEXT

在既有 DevEco/HarmonyOS SDK 中核验 API 14 Stage 模型工程插件和签名版本。执行 `py scripts/sync_design.py --harmony-runtime` 准备包内合成素材与离线许可，在 Rust OHOS 目标运行 `py scripts/build_core.py ohos`。用 DevEco 打开 apps/harmonyos，同步本地插件并构建 entry（AArch64）。本工程使用 HarmonyOS、ArkUI、ImageKit、PDFKit、ShareKit 与 Node-API。设备能力和 API 细节需用正式 SDK 校验。

Windows 上将 Cargo、Gradle、Python 和其他缓存指向 D 盘，原生归档由 artifacts/ 隔离，本地临时构建由 .local/ 隔离。没有可用内核时链接配置报错，客户端无模拟成功回退。
