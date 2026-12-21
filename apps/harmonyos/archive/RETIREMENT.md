# C8-L 退役记录 · 2026-12-21

[历史归档索引及恢复结果](README.md)

在完成下载、摘要、结构和未签名校验后，撤下 0.1.1 的以下两项附件。原有 10 项溯源附件 SHA-256 不变。0.1.0 原无对应 GitHub Release，无旧签名附件需要撤下。未改动任何既有标签。

| 已撤下附件 | GitHub ID | 原 SHA-256 |
| --- | ---: | --- |
| PrivateDocs-0.1.1-phone-arm64-release-signed.app.zip | 901786095 | `b935d48592d4ae72b45955cbf9517854eb0cbaad0de22e1b993136b542c0dc16` |
| PrivateDocs-0.1.1-tablet-arm64-release-signed.app.zip | 901786099 | `6b7eb6ea40687fd6cea5a962dca6bcc5862cd3a217e93df49436592e07f000cb` |

## 本机执行记录

在 [C7 白名单](../../../docs/C7-CLEANUP-WHITELIST.md) 基础上逐文件复核路径、版本、来源和 SHA-256。下表记录历史包，隐去用户根目录。除两份早期未签名手机调试 HAP 位于原构建候选目录外，其余均来自 WN-003 鸿蒙项目的 Release、Debug 或 artifacts 目录。表中 C7 手机 .partial 已与完整原件逐字节摘要匹配。

| 已删除历史文件 | 字节 | 原 SHA-256 |
| --- | ---: | --- |
| PrivateDocs-C5-0.1.0-phone-arm64-release-unsigned.app | 8,166,238 | `1a19dd363bcf7d826d974ff67c6ffbc4d818f4bc0f20db8359424f4fa4f068d2` |
| PrivateDocs-C5-0.1.0-phone-arm64-release-signed.app | 8,180,900 | `fa44dbc7ce55c105c322dc8a5c5639526584cd6a4694cd43411ae4efb9d344c4` |
| PrivateDocs-C5-0.1.0-phone-arm64-release-unsigned.hap | 15,657,345 | `d2fc3c9e7f2b641f50ead8b4341031b389e845ff6bd3e0cc8de5a4005c317227` |
| PrivateDocs-C5-0.1.0-tablet-arm64-release-unsigned.app | 8,166,242 | `a74bbb2170bd383dae8e9eb82c63dc8d8dde7ae11f5cd63ee0ecee20a07b84cd` |
| PrivateDocs-C5-0.1.0-tablet-arm64-release-signed.app | 8,180,905 | `6eb2a9e18b4c6f6ef2c06e46437cbb382a982e34d6e5b914936ad992fdbf1e5e` |
| PrivateDocs-C5-0.1.0-tablet-arm64-release-unsigned.hap | 15,657,348 | `e8a82b62232e9dafa193d29157399519895d7817ec1bc6b4d4bfd6b2440ffb63` |
| PrivateDocs-C5-0.1.0-native-tablet-debug-signed.hap | 15,840,210 | `14125fed2be2b99594debd7ab1765a31178d05db1dec4b9e8caab5f372bd1543` |
| PrivateDocs-0.1.0-arm64-unsigned.hap | 15,894,575 | `1aca93a1cd02a660138c089686d7df6d63d1105753496e2bfd95483427555103` |
| PrivateDocs-C5-0.1.0-arm64-unsigned.hap | 16,066,167 | `06bcc074e3c188f9ec0ac8ebfb05f5f989c995ab2fbd576ec6a890dc81323056` |
| PrivateDocs-C5-0.1.0-arm64-debug-signed.hap | 16,242,493 | `b5573f8e5c06374ac2107ce41d615be65c680a190c4264855cdba1f30ba6b8b6` |
| PrivateDocs-0.1.1-phone-arm64-release-unsigned.app | 8,168,544 | `6d647a63ad559a666472891bbbf62bc7c6f913ea90364ac71b39eb4574e13684` |
| PrivateDocs-0.1.1-phone-arm64-release-signed.app | 8,183,205 | `b935d48592d4ae72b45955cbf9517854eb0cbaad0de22e1b993136b542c0dc16` |
| PrivateDocs-0.1.1-phone-arm64-release-unsigned.app.partial | 8,168,544 | `6d647a63ad559a666472891bbbf62bc7c6f913ea90364ac71b39eb4574e13684` |
| PrivateDocs-0.1.1-tablet-arm64-release-unsigned.app | 8,168,544 | `77217667f0de8d9e5fc230c6901ee4b94b91b014ca17b46225db1bde2d142caa` |
| PrivateDocs-0.1.1-tablet-arm64-release-signed.app | 8,183,206 | `6b7eb6ea40687fd6cea5a962dca6bcc5862cd3a217e93df49436592e07f000cb` |

- 历史文件 15 个，逻辑大小 168,924,466 字节。另删除本次上传、回读及验签临时副本 32 个，共 287,904,044 字节。逐文件删除后复核 47 条路径均不存在，无递归清理。
- 清理步骤前后 C 盘可用空间从 14,213,632,000 增至 14,670,487,552 字节，观测增加 456,855,552 字节。该差值含本轮临时文件，受并行写入及文件系统分配影响。任务开始到清理后可用空间观测净增 167,710,720 字节，不把临时副本重复计入历史包占用。
- 保留 C7 不完整下载取证残片、历史证据与独立恢复归档、加密备份、证书和签名配置。未触碰其他平台、云资源或商店状态。0.1.2 两份签名 APP、两轮四份未签名 APP 的本机哈希以及 GitHub 16 项附件摘要均与操作前一致。
