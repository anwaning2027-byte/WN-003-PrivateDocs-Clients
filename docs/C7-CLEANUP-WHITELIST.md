# C7 清理候选清单（预览；未授权执行）

## C5 安装包白名单

以下六个文件严格来自 C5 固定目录，预览逐个重新计算了 SHA-256。当前保留全部文件，等待所有者审阅后明确授权；本轮未删除，也未清理父目录。

| 文件路径 | 字节 | SHA-256 |
| --- | ---: | --- |
| `C:\Users\win\Documents\Wanning\HarmonyOS\WN-003\Release\Signed\2026-12-16-C5-Phone-Tablet\PrivateDocs-C5-0.1.0-phone-arm64-release-signed.app` | 8,180,900 | `fa44dbc7ce55c105c322dc8a5c5639526584cd6a4694cd43411ae4efb9d344c4` |
| `C:\Users\win\Documents\Wanning\HarmonyOS\WN-003\Release\Signed\2026-12-16-C5-Phone-Tablet\PrivateDocs-C5-0.1.0-tablet-arm64-release-signed.app` | 8,180,905 | `6eb2a9e18b4c6f6ef2c06e46437cbb382a982e34d6e5b914936ad992fdbf1e5e` |
| `C:\Users\win\Documents\Wanning\HarmonyOS\WN-003\Release\Unsigned\2026-12-16-C5-Phone-Tablet\PrivateDocs-C5-0.1.0-phone-arm64-release-unsigned.app` | 8,166,238 | `1a19dd363bcf7d826d974ff67c6ffbc4d818f4bc0f20db8359424f4fa4f068d2` |
| `C:\Users\win\Documents\Wanning\HarmonyOS\WN-003\Release\Unsigned\2026-12-16-C5-Phone-Tablet\PrivateDocs-C5-0.1.0-phone-arm64-release-unsigned.hap` | 15,657,345 | `d2fc3c9e7f2b641f50ead8b4341031b389e845ff6bd3e0cc8de5a4005c317227` |
| `C:\Users\win\Documents\Wanning\HarmonyOS\WN-003\Release\Unsigned\2026-12-16-C5-Phone-Tablet\PrivateDocs-C5-0.1.0-tablet-arm64-release-unsigned.app` | 8,166,242 | `a74bbb2170bd383dae8e9eb82c63dc8d8dde7ae11f5cd63ee0ecee20a07b84cd` |
| `C:\Users\win\Documents\Wanning\HarmonyOS\WN-003\Release\Unsigned\2026-12-16-C5-Phone-Tablet\PrivateDocs-C5-0.1.0-tablet-arm64-release-unsigned.hap` | 15,657,348 | `e8a82b62232e9dafa193d29157399519895d7817ec1bc6b4d4bfd6b2440ffb63` |

六项合计 64,008,978 字节。依据原任务书，至少保留可用 C5 回滚副本及历史证据；删除这些签名/unsigned 包前需所有者审阅本清单并单独明确确认。不得递归删除目录。

## 临时文件盘点

| 路径 | 字节 | SHA-256 | 处理 |
| --- | ---: | --- | --- |
| `C:\Users\win\Documents\Wanning\HarmonyOS\WN-003\Release\Unsigned\C7-0.1.1-2\PrivateDocs-0.1.1-phone-arm64-release-unsigned.app.partial` | 8,168,544 | `6d647a63ad559a666472891bbbf62bc7c6f913ea90364ac71b39eb4574e13684` | 与同目录最终 phone unsigned `.app` 哈希相同；仅作为冗余续传残留候选，等待确认后清理。 |
| `C:\Users\win\Documents\Wanning\HarmonyOS\WN-003\Release\Provenance\C7-0.1.1-2\evidence\build.exit.retry1.partial` | 12 | `bde294368bfed77c2cddf8cec271d398aee9cdbab3b26e1059281bd33adb0120` | 与已核验的 `build.exit` 内容一致；等待确认后清理。 |
| `C:\Users\win\Documents\Wanning\HarmonyOS\WN-003\Release\Provenance\C7-0.1.1-2\final-input\source-with-core.tar.gz.partial` | 12,020,736 | `742e37e73866966bebf0a2b2cddb8417630c1068cf047dd54046c4d0c6be6986` | 不完整归档，不能恢复；尚未获得完整合并输入 tar 的本地副本。为保留取证现场，本轮不清理。 |

**本轮实际删除数：0。** 项目云端运行目录和服务器未删除/销毁。任何后续清理均应按所有者批准的精确文件路径执行。
