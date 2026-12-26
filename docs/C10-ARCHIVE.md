# C10-R2 发行归档与恢复

**C10_ARCHIVE_RESTORE_PASS（2026-12-27，北京时间）**。HarmonyOS NEXT 0.1.4（Build 5），同一 ARM64 通用 App Pack 声明 phone + tablet；应用标识未变。产品提交 `3d02f889574c820426d6b9c8a3f2bfd6fe782ee9`，固定 Rust MIT 内核 `7c182411c4e09fca2dc3f287ed9d4b3eb638828f`、C ABI 1.0。本轮未重新构建、修改功能、替换签名资产或开启收费资源。

## 归档边界

- [公开历史未签名预发行](https://github.com/anwaning2027-byte/WN-003-PrivateDocs-Clients/releases/tag/wn003-harmonyos-0.1.4-build5) 锚定产品提交。5 项附件：未签名 APP.zip、APP-SHA256SUMS.txt、BUILD-METADATA.txt、LLVM-libcxx-NOTICE.txt 和 SHA256SUMS.txt。未签名原始 APP 8,233,286 字节，SHA-256 `0e801bf46db65a9d4958304174f1de39245272814a27249c29fc8ce40d0402e2`。不是可供正式安装或商店发行的签名包。
- 原有私有资产库同名预发行（`wn003-harmonyos-0.1.4-build5`）3 项附件：C10-original.zip、C10-evidence.zip、SHA256SUMS.txt。原始与实际使用工具包逐成员 21/21 一致，不重复存储同一工具包。证据含固定源码、ARM64 静态库、构建日志、未签名 APP、正式签名 APP、签名与恢复记录。未纳入真实配置、SSH 主机记录、口令、私钥、独立证书及 Profile 文件。签名包内嵌证书和 Profile 仅在私库签名包中保留。
- 两库所有 8 项附件已实际下载，SHA-256、ZIP CRC 和解包清单一致。实际恢复原始工具包、证据目录，按原脚本 05-verify.ps1 使用本机既有签名身份复验通过；204 项源输入、645 项 AArch64 ELF 成员、Release 指纹、内嵌 Profile、权限（无新增应用权限）、版本、设备声明、原生库、CRC 和签名包/未签名包内容比对均通过。
- C9 私有证据也已重新实际下载，两份历史正式签名 APP 的内容哈希与本机原件一致；保留远端历史归档并仅在验证后清理本机重复产物。

## 维护记录

此前错误 11014003（初始化密钥库失败）由所有者误记签名口令导致，重新正确输入后成功。没有记录口令及其组成特征，没有更改密钥、发行证书或 Profile。验签仅验证已有签名，无需再次输入口令。

## 恢复与下一阶段

下载私有归档所有附件，校验 SHA256SUMS.txt；解压 C10-original.zip 与 C10-evidence.zip，验证 ARCHIVE-SHA256.txt；将 evidence 内容放入工具包 runs/C10-014-05-02，按 CONFIG.example.json 解析本机已有正式身份和工具路径，运行 windows/05-verify.ps1。不要重建、重签或混用旧包。公开库只供未签名历史资料恢复。具体步骤及正式签名包校验值在私库的 RECOVERY.md 和 Signed/SIGNED-SHA256SUMS.txt。

真机安装、覆盖更新、手机/平板布局、折叠屏与商店验收尚未完成；不声明通过，不自动提交应用市场。等待所有者开启下一阶段。

## 清理完成（C10_ARCHIVE_CLEANUP_PASS）

按已核验的精确白名单清理 232 项，共 360,988,003 字节；C 盘实际增加 361,406,464 字节可用空间。仅移除已回读验证的 C9 正式历史安装包、C10 重复构建/下载/恢复副本和 C10 专用语法依赖缓存。最新版正式签名包已迁入正式归档目录并再次验 SHA-256。保留原始发行签名资产、必要本地配置和签名/验签记录、源码仓库及全部历史远端归档。完整清理白名单及结果保存在本机正式归档目录 CLEANUP-WHITELIST.csv、CLEANUP-RECORD.json。真机及市场验收仍等待所有者开启，不自动继续。
