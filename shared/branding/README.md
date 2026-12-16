# 隐私文档应用图标

`privatedocs-icon-master.png` 是所有者在 C5 提供的唯一视觉母稿。保留原始 PNG 字节，1254 × 1254，1,521,638 字节，SHA-256 `52fd5e40b179c9f4baededc8ba085a7006bc443ba42f881256afe7606a657dde`。

成品使用等比缩放。分层图标保留母稿中的文档、折角、横线和盾牌，背景色从母稿四角采样并延展至画布边缘。Android 单色层使用透明留白保留文档横线和盾牌勾；系统负责着色和裁切。启动图和 iOS 图标保留原稿的方形全幅构图。

| 用途 | 交付资源 |
| --- | --- |
| Android | `res/mipmap-*/ic_launcher.png` 传统五种密度；`mipmap-anydpi-v26` 自适应双层；`mipmap-anydpi-v33` 含单色层。432 × 432 对应 108 dp，图形位于中心 66 dp 安全圆内。 [Android 自适应图标](https://developer.android.com/develop/ui/compose/system/icon_design_adaptive) |
| HarmonyOS NEXT | `AppScope/resources/base/media/launcher_icon.json` 引用两层 1024 × 1024 PNG。应用级和入口 Ability 均引用这份资源，启动窗口沿用单图引用并更新为同一母稿。 [华为图标设计](https://developer.huawei.com/consumer/cn/doc/design-guides/application-icon-0000001953444009/) · [分层资源配置](https://developer.huawei.com/consumer/cn/doc/harmonyOS-guides/layered-image/) |
| iOS | `apps/ios/PrivateDocs/Assets.xcassets/AppIcon.appiconset/AppIcon.png`，1024 × 1024 不透明 RGB，作为 Xcode AppIcon 单尺寸源与商店图标。 [Apple 资源集配置](https://developer.apple.com/documentation/xcode/configuring-your-app-icon) |
| 商店 | `store/google-play-512.png`（512 × 512、32 位 PNG），`store/appgallery-216.png`（216 × 216 PNG）。 [Google Play 图标](https://developer.android.com/distribute/google-play/resources/icon-design-specifications) · [华为素材规范](https://developer.huawei.com/consumer/cn/doc/App/agc-help-app-visual-asset-spec-0000002277607976/) |

在 Windows PowerShell 运行 `scripts/render-release-icons.ps1` 生成资源。可使用 `-PreviewPath` 输出圆形、圆角矩形与 32 像素预览。运行 `python -B scripts/check-release-icons.py` 核对主稿摘要、尺寸、透明度、图标引用及自适应图标的安全范围。
