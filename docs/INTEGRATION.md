# C1 内核接入约定

公开 Rust 内核固定为 7c182411c4e09fca2dc3f287ed9d4b3eb638828f。以子模块的 [C 头文件](../third_party/privatedocs-core/bindings/c-abi/include/wanning_privatedocs.h) 和 [Schema](../third_party/privatedocs-core/shared/schemas) 为准。客户端启动检查 ABI 1.0 和能力限制，UI 参数送入内核统一校验。C1 没有调试替身。各端构建缺少固定 Rust 库时会报错，运行中实际内核错误显示在对应操作。

| 业务动作 | C ABI | 平台责任 |
| --- | --- | --- |
| 能力和版本 | wnpd_abi_version、wnpd_core_version、wnpd_capabilities | 读取真实上限并处理版本不匹配 |
| 导入 | wnpd_session_open、wnpd_session_open_rgba、wnpd_session_info | 系统选择、应用私有快照、可选平台解码及色彩适配、用户确认超限缩小 |
| 编辑、撤销和重做 | wnpd_edit_set、wnpd_edit_step、wnpd_edit_state | 规范化到方向修正后的源图坐标、管理交互草稿及提交顺序 |
| 单图预览、试算及导出 | wnpd_prepare_current、wnpd_prepare_image、wnpd_job_run、wnpd_job_result、wnpd_job_copy | 工作台用编辑坐标预览；压缩试算用正式计划返回前后图及精确字节数；改变计划即使已有试算失效 |
| PDF 和批量 | wnpd_prepare_pdf、wnpd_prepare_batch、wnpd_job_run | 传递依序排列的应用私有输入；PDF 使用读取回调；批量使用读取和交付回调 |
| 进度、取消、错误与释放 | wnpd_job_poll、wnpd_job_cancel、wnpd_job_item、wnpd_release | 工作者执行、UI 查询；终态读取结果与逐项状态后释放；底层错误码原样传出，再转为中文说明 |

用户主动授权应用访问系统文件。单图由同一应用私有快照建立会话，PDF 和批量只从应用私有输入快照读取。标准 JPEG、PNG、WebP 由 Rust 处理图像内容、方向和 ICC。HEIC/HEIF 和明确获准的超限缩小使用平台解码适配；已定方向、转到已知 sRGB、明确 Alpha 约定的 RGBA 缓冲区优先交给 Rust。多图回调需要文件时，由 Rust 生成规范化的无损 PNG 作为适配快照。机型色彩和方向表现须跑共享向量。HarmonyOS API 14 无法可靠取得 WebP 的 EXIF 方向时，普通限额内的 WebP 交 Rust 读取，携带 EXIF 且需要缩小的 WebP 明确拒绝导入。未知配置报错。

Swift 直接调用 [共用薄 C 层](../shared/bridge/client_bridge.h)，Kotlin 通过 JNI，ArkTS 通过 Node-API。Node-API 的不透明句柄以十进制字符串传递，全程保留 64 位值。C 回调仅在 wnpd_job_run 调用期借用源文件路径和生成字节，返回前关闭源流。输出先询问大小，再复制到调用方分配的缓冲区。会话和任务由拥有方释放；执行中句柄可查询进度及申请取消，释放在工作者返回后发生。正式错误码包含 panic 隔离、格式及色彩失败、计划错误、目标大小未达成、内存／输出上限、输入不可用、取消及写入失败。日志和诊断资料使用合成素材。

取消是协作式。进入后台时关闭原图对比并保护预览，活动任务尽力取消。已成功发布的批量文件保留，失败及取消后尚未处理的条目分开显示。批量当前输出到启动前确认的应用私有目录。共用 C 写入器在同目录落临时文件，完整写入并同步后发布，目标冲突计为失败，已存在的文件保持原样。应用可以按项系统分享。系统选择任意目录、在外部文件管理器打开批量目录是独立的原生存储适配事项。

PDF 全部通过 Rust 输出校验后，系统 PDF 渲染器才尝试显示生成文件。失败或取消整份文件停止交付。ABI 1.0 返回累计进度和任务错误，但没有权威失败页字段，客户端仅在能定位失败的阶段显示页号，其余显示整份失败和原因。如所有错误都必须携带页索引，最小候选方案是在后续批准的向后兼容 ABI 上补充结果诊断查询，提供索引有效位和页号。没有可用的页号时保持空值；不通过进度反推。

系统预览及文件交付分别依赖 [Apple PhotosPicker](https://developer.apple.com/documentation/photokit/bringing-photos-picker-to-your-swiftui-app)、[Apple fileExporter](https://developer.apple.com/documentation/swiftui/view-presentation)、[Android ImageDecoder](https://developer.android.com/reference/android/graphics/ImageDecoder)、[HarmonyOS 文件选择器](https://developer.huawei.com/consumer/en/doc/harmonyos-guides/save-user-file/)、[HarmonyOS ImageKit](https://developer.huawei.com/consumer/en/doc/harmonyos-references-V14/js-apis-image-V14/)、[HarmonyOS PDFKit](https://developer.huawei.com/consumer/en/doc/harmonyos-references-V14/pdf-arkts-pdfservice-V14/)和 [HarmonyOS SystemShare](https://developer.huawei.com/consumer/en/doc/harmonyos-references/share-system-share)。
