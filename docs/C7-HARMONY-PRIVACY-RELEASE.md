# WN-003 C7 · 鸿蒙隐私政策整改与发行自动化

状态：`WN_003_HARMONY_AUTOMATION_READY`（准备完成；未构建、未签名、未发行）

## 范围与基线

- 只修改 HarmonyOS NEXT 客户端及 C7 构建/发行文档和脚本。Rust 内核、Android、iOS、官网、密钥及签名身份未改。
- Bundle Name `online.anwaning.privatedocs.native`、APP ID `6917624484363315056` 保持不变。
- HarmonyOS 版本由 `0.1.0 / 1` 提升至 `0.1.1 / 2`。本地源码登记、C5 交付记录和私有仓库 Release 清单未发现 `0.1.1 / 2` 已用于 HarmonyOS；开发者中心当前登记/审核状态未通过账号页面核对，提交前仍须在 AppGallery Connect 确认。
- 手机上的既有 0.1.0 包处于审核流程；本候选不改写或覆盖旧包。

## 隐私整改

- 首次启动先进入完整的离线隐私政策页；确认后才进入应用。返回键及页头不提供跳过路径。
- 通过 HarmonyOS Preferences 在应用本地保存已确认的政策版本字符串，不收集账号或设备标识。版本变化后再次显示政策页。
- 关于页提供永久的“隐私政策（离线全文）”入口。
- 离线政策同步自官网 `https://anwaning.online/legal/apps/privatedocs`，版本 `2026-12-17`。正文覆盖适用范围、两端权限与系统文件授权、本地处理、缓存和清理、系统分享、用户权利、线上共创及隐私咨询渠道。网页读取返回 HTTP 200，并逐段纳入 `PrivacyPolicy.ets`。
- 华为具体审核意见原文未在本地交接、工程文档或验收材料中找到；Gmail 连接要求重新认证，无法读取相关邮件。本候选按官网正式政策执行，所有者应在提交前确认是否还需响应审核意见中的其他逐项要求。

## 手机与平板

- 工作区主内容限制最大宽度 1040 vp 并居中，避免宽屏横向拉伸；既有换行/弹性控件继续按可用宽度排布。
- 手机、平板通过分别构建 `phone` 与 `tablet` deviceTypes 保持原生发行策略；不会在运行时伪装设备类型。
- 仅完成源码适配；未运行 HarmonyOS 编译或设备回归。平板自适应仍待真实构建及手机/平板检查。

## 构建及签名自动化

七个阶段脚本位于 `scripts/harmony-release/`。构建输入固定为当前仓库提交及 Rust 归档 SHA-256 `7d59608f66048e159c05f22e96521642f448c6b8ce8d2c46d538ed9e1455aeff`。CLI 版本及 SHA-256 沿用已实测值 `26.0.1.450` / `a884ba67162d1678a352fbe4eddb233042953429b5bd93802232e0feeb2022c3`。构建为串行 phone/tablet Release App Pack，检查 bundle、版本、deviceType、权限、ArkTS、arm64 原生库和 ZIP CRC。

本机签名复用 `Wanning-HarmonyOS-Release`、既有 Release `.p12`、证书和应用 Profile。华为工具 `pwdInputMode=1` 交互提示密码；脚本参数及日志中不带口令。签后调用 `verify-app`、比对 Profile、核对正式证书指纹，并独立读回 App Pack/HAP 清单。

最终上传对象是已签名的 Release `.app`。华为 HarmonyOS 26.0.0 及以上发布流程要求 Release App Pack；DevEco Studio/AppGallery Connect 上传时会按发行配置重新签名。来源：[华为官方发布签名指南](https://developer.huawei.com/consumer/en/doc/HarmonyOS-Guides/ide-publish-app/)。

`06-旧安装包清理.ps1` 默认只预览，仅能识别两处精确 C5 目录下的 C5 0.1.0 文件；必须显式开关、确认短语、存在两份 C7 签名包，并提供所有者设备验收和远端恢复标记才会删除。当前未删除文件。

## 实际验证与限制

- Windows 静态源码审阅、政策正文逐段核对、manifest 版本核对及签名工具只读帮助/既有 C5 签名包只读验签检查已执行。七个 PowerShell 脚本通过 PowerShell Parser，Linux 构建脚本通过 `bash -n`，Python App Pack 检查器通过 `py_compile`，配置模板通过 JSON 解析，`git diff --check` 通过。
- Python App Pack 检查器曾对现有 C5 手机和平板正式包执行只读回归，版本 `0.1.0 / 1`、设备类型、Release 标志、零项权限、ABI/ArkTS 条目和 ZIP CRC 检查通过；此项不代表新源码已构建。旧包清理脚本只执行预览，列出六个 C5 历史候选，未删除文件。
- HarmonyOS SDK 未在本机安装；本轮未启动云端构建、未编译 ArkTS、未生成 `.app`、未签名、未上传华为或 GitHub Release、未清理资产。
- 华为邮件授权入口暂时不可用；具体验收意见待所有者提供/重新连接后复核。
- 签名前后的真机、商店审核和发布结果均未验证。
