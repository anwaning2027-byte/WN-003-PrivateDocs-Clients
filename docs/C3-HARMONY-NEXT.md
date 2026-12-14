# C3 · HarmonyOS NEXT 构建准备与验证

更新于 2026-12-15。当前交付是 HarmonyOS NEXT 源码、主机测试和 Rust 静态归档。已核验官方 Linux CLI 包、包内许可及流式解压体积，已实测私有标准 Linux Runner。暂无符合条件且已授权的独立 Linux 主机，HAP 尚未生成。

## 基线与实现

- Android 0.1.2 的遮挡框移动已由所有者在 HarmonyOS 4.2 Android 兼容环境复测通过，原 APK 冻结。iOS 同期冻结。本轮没有发起这两端的构建。 [Android 冻结记录](C3-003.md)
- HarmonyOS NEXT 使用候选包名 `online.anwaning.privatedocs.native`，以开发者中心正式登记为准。模块仅声明 `phone`，平板适配待云真机评估。公开 MIT 内核继续固定在 `7c182411c4e09fca2dc3f287ed9d4b3eb638828f`，C ABI 1.0。该提交已包含此前 Android 发现的 EXIF 方向值 0 修复。 [固定内核](https://github.com/anwaning2027-byte/WN-003-PrivateDocs/commit/7c182411c4e09fca2dc3f287ed9d4b3eb638828f) · [平台标识](PLATFORM-IDENTIFIERS.md)
- 通过系统相册或文档选择器读取被授权的文件 URI，校验读取上限和完整长度后写入会话快照。预算内的 JPEG、PNG、WebP 将同一快照的编码字节交给 Rust 确认方向与处理尺寸，JPEG 省去平台的第二次全尺寸解码。PNG 和 WebP 仍读取平台透明度，以维持默认输出格式。HEIC 和经明确批准的尺寸适配继续使用平台解码，核对原始方向、sRGB 转换、实际尺寸、Alpha、行字节和资源上限，再交给同一 C ABI；读取、解码、方向及色彩错误区分显示。错误处理只传递预设提示和错误码，系统选择器回到应用后的 URI 可读时机、异常云图库资源和 HEIC/P3 适配均待真机验证。 [华为 EXIF 接口](https://developer.huawei.com/consumer/en/doc/harmonyos-references-V14/js-apis-image-V14) · [ImageSource 限制](https://developer.huawei.com/consumer/en/doc/harmonyos-references/arkts-apis-image-imagesource/) · [PhotoViewPicker 授权读取](https://developer.huawei.com/consumer/en/doc/harmonyos-guides-V14/photoaccesshelper-photoviewpicker-V14/)
- 编辑器以固定视口坐标绘制和命中八个手柄及遮挡框。松手时只提交有变化的源图像素矩形给现有 ProcessingPlan，预览和正式导出经 Rust 处理，历史记录支持撤销和重做。双指接管时丢弃遮挡草稿，手势取消和应用退到后台也禁止提交。保留已有界面和精确位置输入。 [ArkUI 触摸事件](https://developer.huawei.com/consumer/en/doc/harmonyos-references-V14/ts-universal-events-touch-V14/) · [Scroll 手势交互](https://developer.huawei.com/consumer/en/doc/harmonyos-references-V14/ts-container-scroll-V14/)

## 商业 SDK 与 GitHub Actions 评估

| 项目 | 已核实的结论 |
| --- | --- |
| 正式发布 | 2026-11-30 的 26.0.1 Release。官方配套 CLI 26.0.1.450、商业 SDK 26.0.1、Hvigor 6.26.22、ohpm 26.0.1.220、Node.js 24.14.1，推荐 JDK 21。 |
| 兼容配置 | CLI 内置商用 SDK 作为编译 SDK，工程模型对齐 26.0.1。兼容 API 与目标 API 保持为 5.0.2(14)。该搭配的编译结果和 API 14 运行能力待验证。 |
| 官方 Linux x64 包 | 下载条目显示 Linux(x86) 26.0.1.450，页面标示 2.7 GB。实际文件 commandline-tools-linux-x64-26.0.1.450.zip 为 2,950,052,161 字节（2.75 GiB）。包内版本与官方发布配套一致，SDK 元数据为 HarmonyOS 26.0.1 Release，子版本 26.0.1.130，并包含商业 hms/ets 组件。 |
| 许可 | 已读取包根目录 LICENSE.txt 的 DevEco Studio 使用协议及附件 B《HarmonyOS SDK使用许可协议》。正文第 1.6 节和附件 B 第 3.1 节授予许可持有人为 HarmonyOS 应用开发用途使用 SDK 的有限、免费许可。附件 B 第 4.1(d) 节限制再分发，第 11.9 节限制分包和转授权。实施时由许可持有人在自行控制的 Linux 主机直接从官方渠道取得工具；保留许可原文和声明，仅交付构建产物及测量摘要。厂商公开说明支持 Linux CI，目标托管环境的具体许可条件由所有者在启用前确认。 [华为开发者服务协议](https://developer.huawei.com/consumer/cn/doc/app/hdc-agreement-service-0000002765328539/) · [华为 Linux CI 指引](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/ide-command-line-building-app/) |
| 标准 Actions | 公布规格为私有标准 Linux x64 2 vCPU、8 GB RAM、14 GB SSD。华为 Linux 构建文档列 8 GB 最低、16 GB 推荐内存和 100 GB 磁盘要求。实际空载数据见下节。 |
| 免费额度 | GitHub Free 当前公布 $12/月的包含计算量及 500 MB 产物存储。标准 Linux x64 为 $0.006/分钟，单次 30 分钟上限对应最多 $0.18 的额度，所有者已核实并批准至少 $0.03 免费额度，空载测量仅运行一次，配置上限 5 分钟。没有发起构建任务。 |
| 完整性与解压体积 | SHA-256 与官网下载页提供值一致，为 `a884ba67162d1678a352fbe4eddb233042953429b5bd93802232e0feeb2022c3`。流式解码全部 111,785 个文件成员并通过 CRC，总计 8,343,557,133 字节（7.77 GiB），与 ZIP 目录一致。PGP 签名未单独核验。未在 Windows 创建 SDK 解压树；实际文件系统分配、JDK 及缓存写入和完整构建峰值待在 Linux 构建机测量。 |

已准备只读包校验、空载测量和完整构建资源采样的 [脚本与指引](BUILD.md)。构建日志分别记录 ArkTS 编译、Node-API 和 Rust 链接、HAP 打包与安装状态。 [官方发布公告](https://developer.huawei.com/consumer/cn/information/tools/057074548a064cc88236ae0cb33a0bbc) · [官方下载中心](https://developer.huawei.com/consumer/cn/download/command-line-tools-for-hmos) · [官方配套说明](https://developer.huawei.com/consumer/cn/doc/harmonyos-releases/deveco-studio-new-features-2601/) · [官方 Linux 构建指引](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/ide-command-line-building-app/) · [GitHub 运行器](https://docs.github.com/en/actions/reference/runners/github-hosted-runners) · [GitHub 额度](https://docs.github.com/en/billing/reference/product-usage-included) · [计费单价](https://docs.github.com/en/billing/reference/actions-runner-pricing)

## GitHub Actions 实测

2026-12-15 06:57（北京时间）在私有客户端仓库手动运行一次标准 ubuntu-24.04，镜像版本 ubuntu24 20261129.29.1，无 SDK、构建、产物或 Secrets 操作。任务从启动到结束约 4 秒。Android 和 iOS 工作流未触发。 [空载测量日志](https://github.com/anwaning2027-byte/WN-003-PrivateDocs-Clients/actions/runs/49414200148/job/152097308843)

| 项目 | 空载实测 |
| --- | --- |
| CPU | x86_64，2 个逻辑 CPU |
| 工作区、RUNNER_TEMP、HOME | 同一 /dev/root，总容量 76,887,154,688 字节（71.61 GiB），可用 13,011,894,272 字节（12.12 GiB） |
| 内存 | 系统总量 8,316,874,752 字节（7.75 GiB），可用 7,507,927,040 字节（6.99 GiB），另有约 3.00 GiB swap；观测到的两个 cgroup 层无独立硬限制 |
| 规格判定 | 磁盘总容量低于官方 100 GB 环境条件。实测可用量和官方条件分别记录；完整构建磁盘及内存峰值待首次商业 SDK 构建测量。现以独立 Linux 主机为未签名构建路线。 |

压缩包加流式解码出的逻辑内容共 11,293,609,294 字节（10.52 GiB）。按同盘同时保留两者计算，从本次 Runner 空载可用量扣除后只剩 1,718,284,978 字节（1.60 GiB），在安装依赖或编译前就低于构建脚本的 2 GiB 空间保护线。这个估算尚未计入文件系统分配、源码、JDK、Rust/Hvigor/ohpm 缓存和 HAP。即使分开存储 ZIP，该 Runner 磁盘的总容量也低于官方环境要求。首次实际构建需在合规主机上记录解压落盘、最小可用磁盘、采样内存峰值和 HAP 字节数。

## 低成本独立 Linux 方案

| 方案 | 配置和成本 |
| --- | --- |
| 复用已有主机 | Ubuntu 24.04 Linux x86_64，建议 16 GiB RAM、至少 100 GB 磁盘、建议 160 GB 以上。已有主机满足条件时增量计算成本可为零。所有者确认当前暂无可用主机，私有仓库也无自托管 Runner。 |
| 短时云主机 | DigitalOcean Basic Regular x64 可选 8 vCPU、16 GiB RAM、320 GiB SSD，官方标价约 $0.14286/小时。按 2–4 小时的测量及一次构建计算，主机费约 $0.29–$0.57，税费和可能产生的附加费用另计，以授权时的选区报价为准。当前仅留备选方案，未开通。 [官方价格](https://www.digitalocean.com/pricing/droplets) |

获得主机和许可授权后，在全新工作目录核对系统架构、glibc、磁盘和内存。以短时只读方式取用私有源码，核对提交及公开内核固定引用。在同一台机器使用允许下载的官方包，先核验 SHA-256，再将 ZIP、工具链、Rust 和 Hvigor 缓存置于同一可监测构建卷。运行 [未签名构建指引](BUILD.md)并记录实际占用、返回码和 HAP 结构。将经核验的 HAP、SHA-256、资源摘要和构建日志传回获准的工作区后，按所有者另行授权释放临时主机。测试签名和真机验收由独立授权启动。

## 未签名构建与测试签名

1. 先构建未签名 arm64 HAP，验证 module.json 中的包名、设备类型、ArkTS 字节码和 libentry.so 的 ELF、Node-API 依赖与 Rust 桥接符号，再记录 SHA-256。未签名产物只能证明该次构建和打包结果。
2. 所有者完成实名认证、APP ID 登记和调试配置后，使用单独的调试证书与测试密钥库，以及明确绑定候选包名和调试证书的 Profile。华为云调试页面要求已签名的 HarmonyOS HAP，接受 debug 或 release，且排除 In-house。通用调试 Profile 要登记设备 UDID。本轮未进入账号控制台，目标云机的 UDID 获取方式与测试授权流程需在获准的云会话核实。
3. 待所有者另行批准，可在私有仓库为 `main` 配置专用签名环境，独立于无签名构建，手动运行且只签同一提交已校验的 HAP。环境中配置专用测试密钥库和口令，调试证书与 Profile 也通过受控渠道提供。签名文件只写入临时目录，不进源码、日志、缓存或产物。官方签名工具核对证书、Profile 和最终签名，最终上传已签名 HAP 和 SHA-256。正式签名的材料另存，由发行流程独立管理。当前无 Secrets、证书或密钥操作。

云调试只使用控制台明确显示免费且满足 API 版本的手机，按租用会话验收安装、启动、选图、拖框、双指缩放、历史、正式输出及离线使用。选兼容 API 14 的设备与较新设备，16 位 PNG、动态图片等非 P0 输入维持既有拒绝边界。输入使用合成 PNG、JPEG（无 EXIF、0、方向 6、非法值）、WebP 与 HEIC（含 P3、非对称朝向）；对比遮挡移动前后两处像素。 [创建 APP ID](https://developer.huawei.com/consumer/cn/doc/App/agc-help-create-app-0000002247955506/) · [调试证书](https://developer.huawei.com/consumer/cn/doc/app/agc-help-add-debugcert-0000001914263178/) · [调试 Profile](https://developer.huawei.com/consumer/cn/doc/app/agc-help-add-debugprofile-0000001914423102/) · [云真机签名上传要求](https://developer.huawei.com/consumer/cn/doc/app/agc-help-clouddebug-debugapp-0000002289629821/) · [云真机免费机型](https://developer.huawei.com/consumer/cn/doc/app/agc-help-clouddebug-applyequip-0000002254916518/)

## 实测与产物

| 层次 | 状态 |
| --- | --- |
| 主机测试 | Node.js 24.19.0，6 项通过。覆盖方向值、手柄命中、放大坐标、越界约束、移动提交、取消和双指接管。使用实际 ArkTS 非界面方法的 TypeScript 投影。 |
| 源码静态检查 | 44 个源码文件的通用语法解析、冻结资源、应用标识、手机模块、Schema 及共享桥接符号通过。 |
| C ABI 主机测试 | Windows 实际内核通过编码输入方向回归。合成 HEIC 用独立解码器转为 sRGB RGBA 后，通过原始像素 ABI。8 次像素检查覆盖初始、移动、撤销与重做的预览及正式导出。内核 Release 工作区另外 30 项测试通过，3 项资源探针按既有设置忽略。 |
| Rust OHOS 目标 | Rust 1.96.0 的 aarch64-unknown-linux-ohos Release 构建通过，归档含 645 个 AArch64 ELF 成员并检查了四个关键 ABI 导出。 |
| ArkUI / Node-API 链接 / 未签名 HAP | 待商业版 SDK；本轮无 HAP、HAP 哈希或商用链接数据。 |
| 已签名 HAP / 云真机 | 账号登记、签名及设备授权待所有者确认。设备运行待验收。 |

Rust 静态归档位于 D:/Codex/wanning-privatedocs-clients/artifacts/ohos/arm64-v8a/libwanning_privatedocs.a，47,052,786 字节，SHA-256 `7d59608f66048e159c05f22e96521642f448c6b8ce8d2c46d538ed9e1455aeff`。本轮 ZIP 位于 D:/华为，核验时 D 盘约 42.22 GiB 可用。D 盘为 exFAT，Dirty 标记仍在，未发现实际 I/O 异常。C 盘与 D 盘位于不同物理磁盘，提交快照另行异盘回读验证。
