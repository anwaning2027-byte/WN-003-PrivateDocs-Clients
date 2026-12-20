# WN-003 C7 · 脱敏发行溯源记录

## 已核对基线

- 产品构建源码提交：`3e19643f95802d4c5e04c0838462d9c49b9f98b6`；私有客户端仓库 `main` 已回读包含该提交。
- Rust 子模块：`7c182411c4e09fca2dc3f287ed9d4b3eb638828f`。
- 产品构建输入元数据记录的合并源码归档 SHA-256：`9ca52246321049060c5baea5dc3b3a1e3dfe4b513d092628eb48f4023209800a`。
- 商业 HarmonyOS CLI 26.0.1.450 SHA-256：`a884ba67162d1678a352fbe4eddb233042953429b5bd93802232e0feeb2022c3`（仅记录校验值，商业 SDK 未入仓）。
- Rust OHOS 静态库 SHA-256：`7d59608f66048e159c05f22e96521642f448c6b8ce8d2c46d538ed9e1455aeff`。

## 可本机逐字节校验的输入组件

以下文件位于本地 WN-003 Release/Provenance/C7-0.1.1-2/input-components，已与远端读取值核对：

| 组件 | 字节 | SHA-256 |
| --- | ---: | --- |
| `source-with-core.base.tar.gz` | 18,137,128 | `3235f32b83d77686511d543c0da1e212ebc2499c95d9b15eed137b663329d994` |
| `core-abi-include.tar` | 20,480 | `4c01800f814725445216ba4109c900ed057328bf548f05e01626709ec5d86a00` |
| `c7-index-fix.tar` | 40,960 | `5d82443918887d42c5f7db0ba7be85f880abb08003e389bddb472741e8bae6ce` |

服务器侧脱敏校验记录 SHA-256：

- `c7-build-provenance.sha256`: `bd651f05304c9917de528ff744c76d8c0a5ed65ede901060d19d7410a3a33aed`
- `c7-merge.sha256`: `4d15f93aa9d28aa4a13221553d5201d713c2fbed67d614ed6283af2b871f7bce`
- `c7-index-fix.metadata.txt`: `5c08b3c0e36eef9a760a08c9175ec504ec64dc7fd550515a63e8226333b891e9`
- `core-abi-include.sha256`: `ea31639ee8bb852d2baed524fab5e0882c6f7388234b9d1c7c541afa8cbc61f5`
- `core-abi-include.metadata.txt`: `4ac926e6e0c27f24925be582d0253f350cc11df893dcf707e935e5c2b654d541`
- `source/C7-BUILD-INPUT.txt`: `b998fd56b34b924852543657282fde65b0f5675331432ef12291d96659b146da`
- 修复前构建脚本 SHA-256：`3bd811b01d776c1b2e712fa4abfef8644f0f5200556a96e99e90a7c1e337e6bf`
- 实际构建脚本 SHA-256：`5d90ac91dcfe736aae1c850313f7e7ad3d20298434484759c28d582c72322fa5`

## 恢复限制

远端合并输入归档 `source-with-core.tar.gz` 的已记录哈希是 `9ca522...`。本机在低速 SFTP 传输中止后只留下 `.partial`，该文件未通过完整哈希校验，不能作为恢复副本；远端校验记录亦记载构建源与组件合并关系。构建基线本身可由私有 Git commit、固定 Rust 子模块提交及上表组件复现，但目前不具备该合并 tar 的本地逐字节恢复验证。临时服务器和远端 run 目录必须保留，直至所有者决定后续恢复或销毁。

本记录不含主机地址、SSH 指纹、私钥、签名密钥、口令、Profile 内容或短期下载凭据。远端构建日志已扫描短期华为签名 URL、凭据关键词及电子邮件字段，未发现命中；日志本身仅按私有发行证据管理。

## 2026-12-20 最终归档状态补充

- 所有者确认云服务器中未回传的历史构建证据永久遗失，并接受为已知归档例外。遗失原件为合并构建输入 `source-with-core.tar.gz` 及原始云端快照；原始记录 SHA-256 为 `9ca52246321049060c5baea5dc3b3a1e3dfe4b513d092628eb48f4023209800a`。本机 `.partial` 长 12,020,736 字节，既非完整原件也不通过原件哈希。不得将重建文件认作历史原件。
- 已保存：固定产品源码与 Rust 子模块提交、正式签名手机/平板 App Pack、构建日志/状态/元数据、签名验收和摘要记录。原始输入快照及原始云环境的完整恢复能力不可恢复。
- GitHub 私有 Release 12 项附件本轮经 REST API 回读：10 项非安装包附件下载完整并逐项 SHA-256 与 Release digest 一致；两份签名 `.app.zip` 在单次限时请求及一次有界续传后仍不完整，故不能确认从 GitHub 恢复安装包。TLS 校验保持开启。各失败 partial 保留，未纳入清理。
- 本机 C7 正式包仍可用，phone / tablet 摘要分别为 `b935d48592d4ae72b45955cbf9517854eb0cbaad0de22e1b993136b542c0dc16` 与 `6b7eb6ea40687fd6cea5a962dca6bcc5862cd3a217e93df49436592e07f000cb`。
- 只读核对发现固定 Rust 源码、C ABI 头文件均存在；预编译静态库未纳入源码仓库，后续需按既定构建流程由源生成。本轮未执行构建。
