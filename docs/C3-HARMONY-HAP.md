# C3 HarmonyOS NEXT 构建验收

本次从客户端 `3dc793e497071a54e98a700ba0734eecc2dd8ce2` 开始构建，内核保持固定到 `7c182411c4e09fca2dc3f287ed9d4b3eb638828f`，使用 C ABI 1.0。目标为手机模块 `entry`，Bundle Name 为 `online.anwaning.privatedocs.native`。APP ID `6917624484363315056` 来自所有者提供的登记信息。

## 构建环境与输入

| 项目 | 核对结果 |
| --- | --- |
| 构建机 | DigitalOcean 新加坡，Ubuntu 24.04.5 LTS x86_64，glibc 2.39，4 vCPU，内存 8,326,930,432 字节 |
| 初始磁盘 | 构建分区总容量 165,295,407,104 字节，准备工具前可用 163,070,918,656 字节 |
| Java | OpenJDK 21.0.13.1 |
| 华为命令行工具 | 商业版 Linux x64 26.0.1.450，包内 SDK 26.0.1.130（API 26），Hvigor 6.26.22，ohpm 26.0.1.220，Node.js 24.14.1 |
| CLI 压缩包 | 2,950,052,161 字节，SHA-256 `a884ba67162d1678a352fbe4eddb233042953429b5bd93802232e0feeb2022c3` |
| Rust OHOS 静态库 | 47,052,786 字节，SHA-256 `7d59608f66048e159c05f22e96521642f448c6b8ce8d2c46d538ed9e1455aeff`，远端复核 645 个 AArch64 ELF 成员及四个关键 C ABI 符号 |

通过所有者提供的控制台 ED25519 指纹固定 SSH 主机公钥，并核对 Droplet 的公网标识和区域。分别校验客户端源码快照、固定内核源码快照和预构建归档。校验过的 SDK 文件仅存于授权的主机和本地持有位置。华为包内 `LICENSE.txt` 的 SDK 条款继续适用。 [华为官方下载页](https://developer.huawei.com/consumer/cn/download/command-line-tools-for-hmos)

SDK 传输暂停后保留了约 317 MiB 的服务器分段。恢复时逐段比对与本机原包相同字节范围的 SHA-256，按断点续传，拼接后再核对官方整包 SHA-256。第一次解压发生同目录文件和符号链接冲突，改用独立空目录后解压成功。排除模拟器目录后的树占用 8,462,974,976 字节，逻辑大小为 8,125,876,890 字节，解压耗时 94.09 秒。

Hvigor 的临时 `pnpm` 10.28.2 安装触发了宿主机依赖审计告警。对厂商包装器的独立目录运行审计时确认存在高危公告，涉及不可信工作区或依赖输入。本轮构建只使用已核验的项目快照及固定依赖，临时机未配置 GitHub 或签名凭据。`pnpm` 是构建机工具，HAP 内含依赖以包检查结果为准。后续可在核实华为支持的修复版本后升级。 [pnpm 官方安全公告](https://github.com/pnpm/pnpm/security/advisories) · [版本适用示例](https://github.com/advisories/GHSA-vx52-2968-3vc6)

## 构建结果

首轮构建依据官方资源编译器的报错补装了 Ubuntu `libgl1`。随后 CMake/Ninja 已完成 arm64 原生链接，商业 SDK 的 ArkTS 编译器报告了构造函数字段声明、与 ArkUI 属性同名的字段或方法、缺失导入及状态初始化问题。针对这些实际诊断修正鸿蒙源码和对应设计代码生成器。遮挡手柄继续使用既有尺寸、颜色、坐标与触控区，绘制改为支持兼容版本的圆角背景。系统异常映射、处理计划、版本和内核固定引用保持原契约。

| 检查 | 结果 |
| --- | --- |
| ArkTS 与 ArkUI | 官方商业 SDK、Hvigor 6.26.22，在新源码目录从头编译，34 个任务均执行。ArkTS 阶段 10.38 秒，API 26 专用填充调用的告警消失。仍有平台函数可能抛异常的编译告警。 |
| Rust 与 Node-API | CMake/Ninja arm64 实际编译和链接成功。包内 `libentry.so`、`libc++_shared.so` 均为 AArch64 ELF，`libentry.so` 依赖 `libace_napi.z.so`。链接启用 `--no-undefined`，读回也未发现未解析的 Rust 或桥接 ABI 符号。 |
| HAP | Hvigor 打包和 PackingCheck 通过。读回 ZIP CRC、`module.json`、`ets/modules.abc` 和两份原生库。Bundle Name 已匹配，`entry` 仅声明 `phone`，无应用请求权限。正式编译 SDK 为 HarmonyOS 26.0.1.130，兼容及目标配置均为 5.0.2（API 14）。版本 0.1.0，构建号 1，Debug 模式，未签名。 |
| 本机回归 | `node --test scripts/check_harmony_host.mjs` 6 项通过，涵盖方向归一化、八个遮挡手柄、坐标映射、提交处理计划、手势取消和双指打断。`python -B scripts/check_c1.py` 通过冻结资产、标识、Schema、桥接符号检查，跳过可选宿主语法解析。`git diff --check` 通过。另用合成清单确认 HAP 校验脚本会拒绝网络权限。 |
| 设备验证 | 鸿蒙签名、安装、启动、图片导入、遮挡与原图对比、正式导出及离线运行待云真机验收。Android 0.1.2 和 iOS 保持冻结，本轮无构建。 |

最终产物 `PrivateDocs-0.1.0-arm64-unsigned.hap` 为 15,894,575 字节，SHA-256 为 `1aca93a1cd02a660138c089686d7df6d63d1105753496e2bfd95483427555103`。构建证据包 `build-evidence.tar.gz` 记录环境、SDK 校验及解压、四次构建、检查结果和宿主依赖审计，SHA-256 为 `37cd48b2371fd3f98d82aa0dabc7909f5a0e9b9b7dc9295cc5359fc808e7bbc6`。最终构建用的源码覆盖包 SHA-256 为 `5eb2d5ac6d8988629eb3565dacf49fec6de11aa7afb298d9844b613d8d1427e4`。

## 实测资源

| 指标 | 记录 |
| --- | --- |
| 最终全量构建 | Hvigor 17.658 秒。包含环境、输入归档和 HAP 校验的采样命令共 23.02 秒。 |
| 内存 | 最终构建 cgroup `memory.current` 采样峰值 1,027,198,976 字节（约 0.96 GiB）。主机 `MemAvailable` 最低 6,770,819,072 字节（约 6.31 GiB）。未使用 Swap。 |
| 磁盘 | 最终全量构建相对启动前最大新增占用 60,469,248 字节（57.67 MiB），全量构建期间最低可用 138,988,531,712 字节（约 129.44 GiB）。本轮保留了两次 SDK 解压树及续传分段，整机占用应包含这些诊断文件。 |
| 实例用时 | 从 05:49:59 UTC 启动至 06:44:28 UTC 完成 HAP 和证据包校验，共 54 分 29 秒。实例计费结束时间取决于所有者销毁时间。 |

此结果验证了该 4 vCPU、8 GB、160 GB Linux 实例足以完成本项目未签名构建。华为文档的 100 GB 磁盘要求和推荐内存规格仍适用于环境规划。 [华为命令行构建指引](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/ide-command-line-building-app/)

## 复现与后续签名

按 [构建说明](BUILD.md#harmonyos-next) 准备独立 Linux x86_64 构建目录、JDK 21 和经校验的商业版命令行包。解压排除独立的 `command-line-tools/emulator/*` 目录，使用 `scripts/c3-harmony.sh` 构建。复用静态库时，使用上表的摘要校验同一份归档。使用 `scripts/measure_harmony_resources.py` 记录每秒采样的磁盘与内存数据，并保留 `scripts/check_harmony_hap.py` 的包检查输出。

云真机阶段另行批准后，在受信环境使用独立调试证书创建签名，并以开发者中心的 `online.anwaning.privatedocs.native` 和 APP ID 核对调试 Profile。按云调试流程确认目标手机的调试设备标识及授权，将授权设备纳入 Profile，完成签名后验证包名、证书和签名，再记录签名包的 SHA-256 并上传至华为云调试。 [华为调试证书](https://developer.huawei.com/consumer/cn/doc/app/agc-help-add-debugcert-0000001914263178/) · [调试 Profile](https://developer.huawei.com/consumer/cn/doc/app/agc-help-debug-profile-0000002248181278/) · [云真机上传及调试](https://developer.huawei.com/consumer/cn/doc/App/agc-help-clouddebug-debugapp-0000002289629821/)
