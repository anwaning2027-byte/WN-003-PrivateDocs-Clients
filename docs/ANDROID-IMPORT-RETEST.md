# C2 Android 真机导入修复记录

首轮记录来自 HarmonyOS 4.2 的 Android 兼容环境。旧 APK 已安装并进入首页。图片选择失败及相册入口打开文件管理器由所有者报告。HarmonyOS NEXT 原生客户端和 iOS 客户端代码与构建保持冻结。

## 根因与修复

| 层级 | 证据与修改 |
| --- | --- |
| Android 选择器 | 原应用直接调用 AndroidX PickVisualMedia。设备没有可用 Photo Picker 时，该契约最终启动 ACTION_OPEN_DOCUMENT，能解释所见的文件管理器界面。现在“从相册选择”先检查 Photo Picker，未提供时尝试系统图片 ACTION_PICK，优先匹配可见的 Gallery 系统组件；没有处理者则明确提示。“从文件选择”单独使用系统文件选择器。 |
| Android 读取与解码 | 对用户选择的 content URI 立即读取授权范围内的流，遵守文件描述符偏移，比较声明长度、实际读取长度和快照长度，未知长度仍执行总字节限制。按字节识别格式。JPEG、PNG、WebP 交由 Rust 正常解码，只在 HEIF 或已获缩小许可时调用 ImageDecoder；拒绝部分解码，传递已定向的紧密 sRGB RGBA。临时副本与真实来源分开。 |
| JNI 与诊断 | ABI encoded 路径传递完整字节；RGBA 路径核对长宽与精确字节数，沿用 ABI 1.0 的直通 Alpha、sRGB 和方向 1。诊断使用 I01–I14 及可选数值状态，区分授权、截断、格式、方向、解码、色彩、内核与桥接。诊断不持久化。 |
| 共享内核 | 旧 ABI 在无 EXIF 的 PNG、JPEG 及有效方向 6 上成功，对明确携带 EXIF 未定义方向值 0 的 JPEG 返回 19。最小修复将结构正确的 0 按无方向处理。结构损坏、重复方向、超范围值均保持拒绝。无法仅根据首轮合并提示断定所选文件均触发了这一缺陷。 |

本轮没有添加广泛存储、相册或启动申请权限。旧输入提示曾合并解码错误和方向错误，下一轮请回报提示中的 I 码与附带数值即可，无须提供照片或路径。 [AndroidX Photo Picker](https://developer.android.com/reference/androidx/activity/result/contract/ActivityResultContracts.PickVisualMedia) · [Android Intent](https://developer.android.com/reference/android/content/Intent#ACTION_PICK) · [ContentResolver](https://developer.android.com/reference/android/content/ContentResolver#openAssetFileDescriptor(android.net.Uri,%20java.lang.String))

公开 MIT 内核提交 [7c18241](https://github.com/anwaning2027-byte/WN-003-PrivateDocs/commit/7c182411c4e09fca2dc3f287ed9d4b3eb638828f)，客户端已固定引用。Rust 资源上限、输出校验及 C ABI 1.0 契约沿用现有配置。

## 检查与复测

- Windows 内核的新增回归在旧代码上失败，修复后工作区共 30 通过、3 个原有资源探针忽略。新增检查覆盖 PNG 与 JPEG 的未定义值和缺失值一致、有效方向 6、出界值、截断 TIFF、错误字段类型及重复标签。
- 用新旧 Windows C ABI 对合成文件复验。旧 DLL 对 JPEG 方向 0 返回 19，新 DLL 成功；无 EXIF PNG、普通 JPEG、方向 6 的 JPEG 均成功，非法方向仍返回 19。HEIC 通过独立解码器转为紧密 RGBA 后由新 DLL 接收；这一检查覆盖 ABI 数据契约。Android 平台解码及设备 URI 授权由 Android 仪器化测试和下一轮设备复测验证。
- [Android Actions](https://github.com/anwaning2027-byte/WN-003-PrivateDocs-Clients/actions/runs/49276473284) 中 6 项 JVM 测试全部通过，Android 仪器化测试 APK 编译成功，设备测试尚未运行。首次 CI 查出 PDF 预览仍调用导入缓存目录，已修正访问级别；第二次 CI 查出仪器化断言引用了错误的尺寸字段，已更正为 Android Source.size。第三次标准运行器编译、Rust 链接、APK 打包及签名校验通过。三轮任务按运行时间折算约 0.108 美元，在已核实的免费额度范围内。
- 至本报告，HarmonyOS 4.2 Android 兼容环境仍待所有者安装和回归。相册兼容入口的实际提供者、单选及多选、真实 Content URI 授权、HEIC 设备解码和方向显示均待记录。测试文件仅使用合成样本。

## 调试 APK 与签名

客户端构建提交 [509164a](https://github.com/anwaning2027-byte/WN-003-PrivateDocs-Clients/commit/509164a0dcc5e21011d12bb82b0426518d8f7f2b)。0.1.1（versionCode 2）调试 APK 仅包含 arm64-v8a，已通过 ELF LOAD 和 ZIP 的 16 KiB 对齐、专用测试证书及打包权限检查。大小 36778139 字节，SHA-256 **a27ed18756aedfda0a783b41a679f3633bf8f3cf9ac41c30339f54f88a6d26d0**。D 盘文件为 D:/Codex/wanning-privatedocs-clients/artifacts/c2/49276473284/android/PrivateDocs-debug-arm64-v8a.apk。C 盘的独立物理磁盘恢复副本已回读并匹配同一 SHA-256。GitHub Actions 云端产物已清理。

旧 APK 的临时证书 SHA-256 为 cee9f05c0ea5221d905175957633c19ecef546342d61f4dd39dc95a3702198dc，旧私钥没有保留。新版使用专用调试签名，证书 SHA-256 为 87d12a5a5c5d70d927f2758d2685f30d72e2275e510c0c83bc6cb4e55065d62c。首次切换需卸载旧版，卸载会清除旧应用的私有数据。后续签名稳定版应使用同一包名、证书及可升级版本号。私钥仅保存在授权的私有仓库 Secret 和当前 Windows 用户保护的异盘恢复副本中。

Android 修复轮停在候选交付与真机复测，iOS 和 HarmonyOS NEXT 没有触发构建。
