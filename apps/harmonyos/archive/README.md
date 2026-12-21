# 隐私文档 · HarmonyOS NEXT 历史归档

**0.1.0 与 0.1.1 已退役，归档安装包均未签名、不再维护，不作为当前推荐安装版本。** 不可直接安装，不用于市场提审。当前候选为 [0.1.2 Build 3](https://github.com/anwaning2027-byte/WN-003-PrivateDocs-Clients/releases/tag/wn003-harmonyos-0.1.2-build3)，本次操作未改变其验收和审核状态。

应用标识为 `online.anwaning.privatedocs.native`，设备分手机与平板，均为 ARM64。Rust 内核固定在 `7c182411c4e09fca2dc3f287ed9d4b3eb638828f`。本目录只放索引，二进制附件保存在 GitHub Releases。下载后先按各表校验 SHA-256。APP 文件名附加了 `.zip`，内容为原始未签名 App Pack，恢复原名只需去掉最后的 `.zip`。独立 HAP 与各自 APP 中的 `entry-default.hap` 内容相同，早期 Debug HAP 单独列出。

## [0.1.0 · Build 1](https://github.com/anwaning2027-byte/WN-003-PrivateDocs-Clients/releases/tag/wn003-harmonyos-0.1.0-build1)

Release 产品输入 [`3ca0dce962734296c3ed3faebf89ccb24d09b88b`](https://github.com/anwaning2027-byte/WN-003-PrivateDocs-Clients/commit/3ca0dce962734296c3ed3faebf89ccb24d09b88b)。

C5 手机、平板 Release APP 和独立 HAP 来自 [原始构建记录](../../../docs/C5-HARMONY-PHONE-TABLET-RELEASE.md)。新增归档标签固定 C5 提交。平板构建使用相同源码在构建副本中单独声明 tablet。另有两次手机 Debug 构建，文件名加上阶段与用途便于区分，未改动字节。

- [C3](../../../docs/C3-HARMONY-HAP.md) 从 `3dc793e497071a54e98a700ba0734eecc2dd8ce2` 起步，使用构建修正覆盖包（SHA-256 `5eb2d5ac6d8988629eb3565dacf49fec6de11aa7afb298d9844b613d8d1427e4`），对应修正提交 `5e435614c7b642e8976d5dc124e038ca79aedae6`。不归因于 C5 标签。
- [C5 调试构建](../../../docs/C5-HARMONY-DEBUG.md) 与 C5 Release 的客户端输入提交相同。

| 附件下载 | 字节 | SHA-256 |
| --- | ---: | --- |
| [PrivateDocs-C5-0.1.0-phone-arm64-release-unsigned.app.zip](https://github.com/anwaning2027-byte/WN-003-PrivateDocs-Clients/releases/download/wn003-harmonyos-0.1.0-build1/PrivateDocs-C5-0.1.0-phone-arm64-release-unsigned.app.zip) | 8,166,238 | `1a19dd363bcf7d826d974ff67c6ffbc4d818f4bc0f20db8359424f4fa4f068d2` |
| [PrivateDocs-C5-0.1.0-phone-arm64-release-unsigned.hap](https://github.com/anwaning2027-byte/WN-003-PrivateDocs-Clients/releases/download/wn003-harmonyos-0.1.0-build1/PrivateDocs-C5-0.1.0-phone-arm64-release-unsigned.hap) | 15,657,345 | `d2fc3c9e7f2b641f50ead8b4341031b389e845ff6bd3e0cc8de5a4005c317227` |
| [PrivateDocs-C5-0.1.0-tablet-arm64-release-unsigned.app.zip](https://github.com/anwaning2027-byte/WN-003-PrivateDocs-Clients/releases/download/wn003-harmonyos-0.1.0-build1/PrivateDocs-C5-0.1.0-tablet-arm64-release-unsigned.app.zip) | 8,166,242 | `a74bbb2170bd383dae8e9eb82c63dc8d8dde7ae11f5cd63ee0ecee20a07b84cd` |
| [PrivateDocs-C5-0.1.0-tablet-arm64-release-unsigned.hap](https://github.com/anwaning2027-byte/WN-003-PrivateDocs-Clients/releases/download/wn003-harmonyos-0.1.0-build1/PrivateDocs-C5-0.1.0-tablet-arm64-release-unsigned.hap) | 15,657,348 | `e8a82b62232e9dafa193d29157399519895d7817ec1bc6b4d4bfd6b2440ffb63` |
| [PrivateDocs-C3-0.1.0-phone-arm64-debug-unsigned.hap](https://github.com/anwaning2027-byte/WN-003-PrivateDocs-Clients/releases/download/wn003-harmonyos-0.1.0-build1/PrivateDocs-C3-0.1.0-phone-arm64-debug-unsigned.hap) | 15,894,575 | `1aca93a1cd02a660138c089686d7df6d63d1105753496e2bfd95483427555103` |
| [PrivateDocs-C5-0.1.0-phone-arm64-debug-unsigned.hap](https://github.com/anwaning2027-byte/WN-003-PrivateDocs-Clients/releases/download/wn003-harmonyos-0.1.0-build1/PrivateDocs-C5-0.1.0-phone-arm64-debug-unsigned.hap) | 16,066,167 | `06bcc074e3c188f9ec0ac8ebfb05f5f989c995ab2fbd576ec6a890dc81323056` |
| [LEGACY-NOTICES.txt](https://github.com/anwaning2027-byte/WN-003-PrivateDocs-Clients/releases/download/wn003-harmonyos-0.1.0-build1/LEGACY-NOTICES.txt) | 169,740 | `cc1ea08850fc344797d8525c3075743e82b99af714360c398e89e8c8b1ca897c` |
| [LEGACY-SHA256SUMS.txt](https://github.com/anwaning2027-byte/WN-003-PrivateDocs-Clients/releases/download/wn003-harmonyos-0.1.0-build1/LEGACY-SHA256SUMS.txt) | 811 | `99737ba02f04fed2ae17e71d279b85fbe57106f35e8347e6fb463f87f35e895e` |

## [0.1.1 · Build 2](https://github.com/anwaning2027-byte/WN-003-PrivateDocs-Clients/releases/tag/wn003-harmonyos-0.1.1-build2)

Release 产品输入 [`3e19643f95802d4c5e04c0838462d9c49b9f98b6`](https://github.com/anwaning2027-byte/WN-003-PrivateDocs-Clients/commit/3e19643f95802d4c5e04c0838462d9c49b9f98b6)。

沿用原有 C7 标签与 Release。两份原始未签名 APP 与历史 SHA256SUMS.txt 相符。HAP 从各自未签名 APP 中逐字节读取，没有重新生成。0.1.1 手机正式审核未通过。旧报告和签名清单仅反映当时情况，旧签名附件已撤下。原始完整云端构建输入永久丢失的 [C7 例外](../../../docs/C7-CLOSEOUT.md) 保持不变，本次验证只覆盖新归档。

| 附件下载 | 字节 | SHA-256 |
| --- | ---: | --- |
| [PrivateDocs-0.1.1-phone-arm64-release-unsigned.app.zip](https://github.com/anwaning2027-byte/WN-003-PrivateDocs-Clients/releases/download/wn003-harmonyos-0.1.1-build2/PrivateDocs-0.1.1-phone-arm64-release-unsigned.app.zip) | 8,168,544 | `6d647a63ad559a666472891bbbf62bc7c6f913ea90364ac71b39eb4574e13684` |
| [PrivateDocs-0.1.1-phone-arm64-release-unsigned.hap](https://github.com/anwaning2027-byte/WN-003-PrivateDocs-Clients/releases/download/wn003-harmonyos-0.1.1-build2/PrivateDocs-0.1.1-phone-arm64-release-unsigned.hap) | 15,665,689 | `222b9a2382acdf3d2c95dac62c93ab40ddbc7f21714c5f947831c322b1ca5f8f` |
| [PrivateDocs-0.1.1-tablet-arm64-release-unsigned.app.zip](https://github.com/anwaning2027-byte/WN-003-PrivateDocs-Clients/releases/download/wn003-harmonyos-0.1.1-build2/PrivateDocs-0.1.1-tablet-arm64-release-unsigned.app.zip) | 8,168,544 | `77217667f0de8d9e5fc230c6901ee4b94b91b014ca17b46225db1bde2d142caa` |
| [PrivateDocs-0.1.1-tablet-arm64-release-unsigned.hap](https://github.com/anwaning2027-byte/WN-003-PrivateDocs-Clients/releases/download/wn003-harmonyos-0.1.1-build2/PrivateDocs-0.1.1-tablet-arm64-release-unsigned.hap) | 15,665,692 | `d7942bb6a25aa6bff5637a3fde4e73f5a8750facd12da5e867999dde09e198c7` |
| [LEGACY-NOTICES.txt](https://github.com/anwaning2027-byte/WN-003-PrivateDocs-Clients/releases/download/wn003-harmonyos-0.1.1-build2/LEGACY-NOTICES.txt) | 169,740 | `cc1ea08850fc344797d8525c3075743e82b99af714360c398e89e8c8b1ca897c` |
| [LEGACY-SHA256SUMS.txt](https://github.com/anwaning2027-byte/WN-003-PrivateDocs-Clients/releases/download/wn003-harmonyos-0.1.1-build2/LEGACY-SHA256SUMS.txt) | 563 | `8384fd2ee7dbecfad0b8ffee8c25d70c356512bdcf9507409c8b44bd56777710` |

## C8-L 恢复验收 · 2026-12-21

两个版本共 14 项新附件已从 GitHub 通过 HTTPS 实际下载，逐项与服务器摘要、本机原件比对成功。每版的 LEGACY-SHA256SUMS.txt 覆盖该版新增附件中清单自身以外的文件。LEGACY-NOTICES.txt 汇集第一方及第三方许可说明，未改写历史安装包。

- 校验 4 份 APP、4 份 Release HAP 和 2 份 Debug HAP 的成员唯一性、CRC、应用标识、版本、构建模式、设备、权限和 ARM64 载荷。4 个内层 HAP 的哈希分别与独立下载件相符。
- 对外层 APP、内层 HAP 与独立 HAP 核对 ZIP 成员边界及签名块。华为 hap-sign-tool 对 4 份 APP 和 6 份 HAP 均明确返回 `No Hap Signing Block before ZIP Central Directory`。没有用一般性验签失败代替未签名判断。
- 全部使用历史原始未签名文件，未脱签、重构建或重签。正式签名 APP 的三个成员与原始 APP 一一相同。C5 两份调试签名 HAP 除签名工具新增的 `.pages.info` 外，原始成员内容完全相同。未删除或改写包内成员。可恢复范围为未签名原件，不承诺由此还原原始签名文件。
- 详见 [退役记录](RETIREMENT.md)。
