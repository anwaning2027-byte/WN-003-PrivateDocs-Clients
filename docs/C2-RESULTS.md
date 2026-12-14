# C2 原生构建和风险验证报告

本次验证以已批准的 C1 原生候选为基础。UI-0、UI-1、P0 范围、Rust 内核 6f1a191e79718b296de23ffb90388ea5913dcf70 及 C ABI 1.0 均经完整性复核。客户端远端为私有，Rust 内核为公开 MIT。

## 平台结果

| 平台 | 静态检查 | 平台编译 | 原生链接 | 生成的候选产物 | 安装 | 真机测试 |
| --- | --- | --- | --- | --- | --- | --- |
| Android | 通过 | Compose 通过 | Rust C ABI 通过 | 调试签名 arm64-v8a APK | 待所有者安装 | 待验证，包括 16 KiB 系统实机 |
| iOS | 通用源码检查通过 | Xcode 16.4 的 arm64 模拟器、iPhoneOS 编译通过 | 两个目标均链接实际 Rust C ABI | 无签名 arm64 模拟器 ZIP，iPhoneOS 做无签名链接验证 | 模拟器启动和真机安装均待验证 | 待验证 |
| HarmonyOS NEXT | 两轮源码复审及通用语法检查通过 | 待商业 SDK | OHOS Rust 归档通过，HAP 链接待验证 | 待生成 | 待验证 | 暂无真机 |

- [第一轮 Android 与 iOS 排队记录](https://github.com/anwaning2027-byte/WN-003-PrivateDocs-Clients/actions/runs/49262540297) 中，Android 构建及 APK 校验通过。Apple Silicon macOS 任务等待运行器期间取消，未进入构建。
- [第二轮 Android](https://github.com/anwaning2027-byte/WN-003-PrivateDocs-Clients/actions/runs/49263924120) 使用提交 ac938ab189887d954d85e3e45b7d3204a86d1738，包含 PDF 系统保存后的读回检查。两份 arm64-v8a 原生库的所有 ELF LOAD 段均为 16,384 字节对齐，APK 整体通过 zipalign -c -P 16，验证 Android Debug v2 签名。包名为 online.anwaning.privatedocs，打包清单内未发现 INTERNET 权限声明。
- [iOS 首次实际构建](https://github.com/anwaning2027-byte/WN-003-PrivateDocs-Clients/actions/runs/49264833793) 在 Intel macOS 15 的 Xcode 16.4 上产生了 aarch64-apple-ios 和 aarch64-apple-ios-sim Rust 静态库。Swift 编译报水印文本键路径类型错误，提交 0eed22f 修正了该错误。
- [iOS 第二次实际构建](https://github.com/anwaning2027-byte/WN-003-PrivateDocs-Clients/actions/runs/49266515270) 编译越过水印文本错误，Xcode 报 App.swift 的 SwiftUI 主表达式无法在合理时间内完成类型检查。提交 f7a4ecf 将路由、系统文件交互、确认弹窗及结果预览拆为独立视图属性。已通过本地语法和静态复核。
- [iOS 第三次实际构建](https://github.com/anwaning2027-byte/WN-003-PrivateDocs-Clients/actions/runs/49269088926) 在标准 Intel macOS 15 和 Xcode 16.4（16F6）使用提交 f4ba0039696dc036fad7883b5a7df6507314824e。SwiftUI 及共用 C 桥编译通过，arm64 模拟器与 iPhoneOS 均链接了对应 Rust 静态库。两个目标均返回 BUILD SUCCEEDED，并通过 Mach-O 目标平台和 C ABI 导出检查。

## 已复核的风险

- **1200 万像素及资源**　固定内核允许最大 4,194,304 像素、单边 4,096、编码输入 16 MiB、RGBA 输入 20 MiB。Windows C ABI 以合成的 4000 × 3000 JPEG、WebP、PNG 原样输入，均返回资源限制。另以显式授权缩小的条件模拟平台转接，将图片适配为 2364 × 1773 RGBA，输入 16,765,488 字节，750,000 字节压缩目标实际得到 442,221 字节，宽高保持，遮挡抽样像素吻合。测量进程峰值约 143.4 MiB，包含生成平台替代输入的 Pillow 进程内开销，移动设备峰值待真机测量。
- **HEIC、EXIF、P3**　Windows Core 回归覆盖 EXIF 八方向、RGB ICC 和 P3，独立参考最大通道差值为 1。HarmonyOS 源码复核补充了 PixelMap 实际 RGBA 格式检查、sRGB 转换后核对、异常导入临时文件清理和输入长度一致性检查。iOS ImageIO、Android ImageDecoder 和 HarmonyOS ImageKit 的实际 HEIC 行为需用共享场景测试。 [HarmonyOS API 14 ImageKit](https://developer.huawei.com/consumer/en/doc/harmonyos-references-V14/js-apis-image-V14/)
- **遮挡、压缩及 PDF**　固定内核 Windows Release 回归 29 项通过，原标记的 3 项资源探针分开执行。包含遮挡差分、元数据清理、目标字节、取消、批量失败隔离和 PDF 独立读回。4 页合成照片生成 24,681,954 字节，测量峰值约 69.2 MiB。高熵替代样本使第 4 页前后的累计输出超限，任务返回 36、可取结果 0 字节。内核仍采用最多 64 页、32 MiB PDF 输出及 256 MiB 工作预算，不改变全份验证后才交付的契约。
- **系统文件及 PDF 落盘**　Android 的文件选择器创建新副本，PDF 保存时逐块读回并核对正式结果字节，失败时尝试移除本次选择器创建的未成品；提供者拒绝清理时界面明确提示。系统文档提供者可能先创建路径，多端任意文件提供者的事务式可见性仍待验证。iOS 用系统 fileExporter，HarmonyOS 用文件选择器和同步写入。C ABI 1.0 对部分 PDF 失败仅提供任务错误，失败页仍遵循 C1 记录。 [Android 存储访问框架](https://developer.android.com/training/data-storage/shared/documents-files) · [HarmonyOS 文件选择器](https://developer.huawei.com/consumer/en/doc/harmonyos-guides/save-user-file)
- **后台及缓存**　源码复核覆盖 Android 安全窗口、iOS 场景切换遮罩、HarmonyOS Ability 生命周期、应用私有快照、会话启动清理和批量实际写入后再标记保存。各系统任务切换器、强杀重启、外部文件授权、保存副本、系统分享及批量仍需真机验证。

## HarmonyOS NEXT 审阅与阻塞

第一轮核对 API 14 的 Stage 工程、ArkUI 交互与商业 API 的来源，包括 ImageKit、文件选择、PDFKit 和 ShareKit。第二轮核对固定 Rust AArch64 归档、C++/Node-API 异步传递、64 位句柄、CMake 接线和生成资源，复跑通用语法与 Schema 检查。aarch64-unknown-linux-ohos 的实际 Rust Release 静态归档已从固定提交重建，47,052,778 字节，含 645 个 AArch64 ELF 对象和导出的 C ABI 符号。

官方商业 SDK 及其匹配的 DevEco Command Line Tools 未获得可用构建环境。标准 GitHub 运行器没有预装商业 SDK，本机保留不安装大型 SDK 的约束。ArkTS/ArkUI 实际类型编译、Node-API / Rust 的 HAP 链接及 HAP 打包均待验证；当前暂无 HarmonyOS NEXT 真机。 [华为 Command Line Tools](https://developer.huawei.com/consumer/en/doc/harmonyos-guides/ide-command-line-building-app/) · [HarmonyOS 5.0.2 SDK 说明](https://developer.huawei.com/consumer/en/doc/atomic-releases/atomic-releasenotes-502/)

## 交付与复验

- Android 交付文件为 D:/Codex/wanning-privatedocs-clients/artifacts/c2/49263924120/android/PrivateDocs-debug-arm64-v8a.apk，共 36,761,599 字节。SHA-256 为 **57d07c76a7ac922aa40dee3b034e2db20c7c7240a0b02e25e2e680b0a324aee5**。下载后已再次验证全部 ELF 成员及校验和。Android 两次构建的 Actions 云端产物均已删除，GitHub 查询各运行的剩余产物数为 0。D 盘保留最新候选和验收记录。
- iOS 模拟器 ZIP 保存在 D:/Codex/wanning-privatedocs-clients/artifacts/c2/49269088926/ios/PrivateDocs-iphonesimulator.zip，共 5,799,967 字节。SHA-256 为 **ec79024e68a9256fac06851d21368ae192969cf1ab39d9578b8ded72e7d9cd0e**。已回读校验 ZIP、Mach-O arm64 模拟器平台、应用标识及随包素材，云端产物已清理。iPhoneOS 输出用于无签名构建验证，真机安装和签名另行记录。
- 按运行器实际开始至结束时间逐作业向上取整，第三轮 iOS 折算约 0.620 美元，C2 已执行任务累计约 1.554 美元。这是依据公开费率的估算。所有者核实本月免费计算起始余额为 12 美元，本次只使用已授权范围内的标准实例。 [GitHub Actions 费用口径](https://docs.github.com/en/billing/reference/actions-runner-pricing)
- D 盘 Dirty 标记依旧存在，执行期间未观察到实际读写或断连异常。本机未新增移动 SDK。阶段源码另存 C 盘恢复归档，并以提交的各 Git 对象和固定内核引用回读复核。
- C2 的 Android 和 iOS 构建交付已完成。已冻结 Android APK 并等待所有者真机测试，HarmonyOS 保留现有候选。继续停在 C2，待 Android 真机反馈后统一评估进入 C3。

[复现构建步骤](BUILD.md) · [真机复验记录表](C2-DEVICE-TEST.md) · [共享测试向量](../shared/TEST-VECTORS.md)
