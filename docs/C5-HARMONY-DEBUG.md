# WN-003 · C5 HarmonyOS NEXT 未签名调试 HAP

2026 年 12 月 16 日，在所有者提供的 Ubuntu 24.04.5 LTS x86_64 主机执行单次商业 SDK 构建。构建输入为客户端 `3ca0dce962734296c3ed3faebf89ccb24d09b88b`，固定 Rust 内核 `7c182411c4e09fca2dc3f287ed9d4b3eb638828f` 及 C ABI 1.0。沿用已校验的 ARM64 Rust 静态库，源码及工具分别核对 SHA-256。

| 检查 | 结果 |
| --- | --- |
| 官方工具 | Linux x64 Command Line Tools 26.0.1.450，商业版 HarmonyOS SDK 26.0.1.130，Hvigor 6.26.22，ohpm 26.0.1.220，Node.js 24.14.1，Ubuntu OpenJDK 21.0.13.1。官方 ZIP 为 2,950,052,161 字节，分段续传后整包 SHA-256 与官方 `a884ba67162d1678a352fbe4eddb233042953429b5bd93802232e0feeb2022c3` 一致。 |
| ArkTS 与 Node-API | Hvigor 34 个任务全部执行，ArkTS 编译、CMake/Ninja 链接、资源编译、PackageHap 与 PackingCheck 通过。包内有 `ets/modules.abc`、ARM64 `libentry.so` 与 `libc++_shared.so`，独立读回验证 Node-API 依赖 `libace_napi.z.so` 及未解析 Rust／C 桥接符号检查通过。 |
| 应用标识 | `online.anwaning.privatedocs.native`，已登记 APP ID `6917624484363315056`，版本 `0.1.0`／`1`，兼容及目标为 5.0.2（API 14），`entry` 模块仅声明 `phone`，无应用请求权限，ARM64。 |
| 图标 | 从编译清单和 `resources.index` 读回应用、`EntryAbility` 及启动窗口的实际资源 ID。SDK 将两个 1024 × 1024 分层图缩为 512 × 512；前景可见边界与等比缩小的源图一致，合成图与双线性缩小参照的 RGB 每通道最大差为 5／255。独立的 216 × 216 启动窗口图与源图逐像素一致。系统桌面及启动窗口显示待真机确认。 |
| 交付物 | `PrivateDocs-C5-0.1.0-arm64-unsigned.hap`，16,066,167 字节，SHA-256 `06bcc074e3c188f9ec0ac8ebfb05f5f989c995ab2fbd576ec6a890dc81323056`。构建证据压缩包 SHA-256 `f50539c4a86f3123ca5e8725455b977f1d02713f1b8597de9e605e58a8535aba`。 |

## 构建资源

主机为 4 vCPU，内存 8,326,930,432 字节，无 Swap。商业 CLI 解压省略模拟器，耗时 114.721 秒，落盘 8,462,991,360 字节，逻辑大小 8,125,876,890 字节。保留的分段和合并后的 SDK 原包各占约 2.95 GB。主机从启动到 HAP 和日志包校验约 1 小时 14 分，耗时主要用于本机上传。

Hvigor 用时 29.190 秒，其中 ArkTS 15.911 秒。含独立包校验的采样命令用时 41.04 秒。该阶段磁盘新增采样峰值为 97,931,264 字节，最低可用磁盘 147,809,329,152 字节，主机可用内存最低 6,815,272,960 字节。当前测量覆盖整机采样，无法给出单独 Hvigor 进程的内存峰值。

## 复现与待验

按 [构建指引](BUILD.md#harmonyos-next) 使用扣除模拟器后的官方工具包，在干净的源码目录执行 `scripts/c3-harmony.sh`。复用归档时核对 `libwanning_privatedocs.a` 的 SHA-256 `7d59608f66048e159c05f22e96521642f448c6b8ce8d2c46d538ed9e1455aeff`。校验工具在本轮检查了归档中 645 个 AArch64 ELF 成员及关键 ABI 符号。

编译保留了既有 ArkTS 异常提示、模块 SemVer 和 clang 工具链参数警告。厂商包装器安装的 `pnpm 10.28.2` 报告一项高危宿主依赖告警，按 C3 已记录的构建主机风险跟踪。该构建由普通用户在独立主机使用固定的工程输入完成。 [C3 构建风险记录](C3-HARMONY-HAP.md)

本轮 HAP 未签名。调试签名可按 C4 的本地流程准备，以获准的独立调试证书和当前授权设备的 Profile 核对包名、证书、有效期及设备范围。完成验签后再测安装、桌面图标、启动、合成图导入、不透明遮挡与离线导出。历史 C4 的 UI 与交互验收状态见原记录，正式发行签名与真机复测仍待完成。 [C4 调试签名](C4-HARMONYOS-SIGNING.md) · [设备验收矩阵](C4-HARMONYOS-DEVICE-TEST.md)
