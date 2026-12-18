# WN-003 当前交接

## 当前状态

HarmonyOS NEXT C7 隐私政策整改和发行脚本已完成，候选状态：`WN_003_HARMONY_AUTOMATION_READY`。尚未触发云端构建、生成新包、签名或发布。

## 固定信息

- 当前 HarmonyOS 源码计划版本：0.1.1（versionCode 2）。
- Bundle Name：`online.anwaning.privatedocs.native`；APP ID：`6917624484363315056`。
- Rust 内核：ABI 1.0，提交 `7c182411c4e09fca2dc3f287ed9d4b3eb638828f`；OHOS 静态归档 SHA-256 见 C7 报告。
- 正式签名别名 `Wanning-HarmonyOS-Release`。调试与正式身份保持隔离。
- 构建工具采用已验证的华为商业 Linux CLI 26.0.1.450、SDK 26.0.1.130、Hvigor 6.26.22、JDK 21；无本地移动 SDK 安装。
- 手机当前旧版仍处于审核流程。HarmonyOS 状态不得写成已上架。

## 后续顺序

1. 先在 AppGallery Connect 核对 version 0.1.1/build 2 未被占用，并确认华为最新审核意见已逐项满足。
2. 按 `鸿蒙发行操作指南.md` 配置本地非敏感 `config.local.json`，从云控制台固定 SSH 主机指纹。
3. 人工启动 01 上传、02 串行云端构建、03 回传、04 使用本机 Release 签名并验签。
4. 由所有者安装测试并确认手机、平板实际结果；随后 05 同步私有 GitHub 并验证下载恢复。
5. 最后才考虑清理；06 默认预览。云服务器销毁由所有者在确认交付后手动完成。

## 未完成验证

ArkTS 真实编译、手机和平板 Release 构建、HarmonyOS 设备实测、AppGallery Connect 提交/审核均待执行。华为审核邮件未能读取（Gmail 集成需重新认证）；当前政策文本来自正式官网页面。
