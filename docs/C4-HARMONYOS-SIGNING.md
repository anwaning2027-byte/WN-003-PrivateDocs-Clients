# WN-003 HarmonyOS NEXT · C4 签名记录

## 冻结输入

- 私有客户端 `main` 与 C3 提交 `5e435614c7b642e8976d5dc124e038ca79aedae6` 一致。固定公开内核 `7c182411c4e09fca2dc3f287ed9d4b3eb638828f`，C ABI 1.0。
- 目标应用「隐私文档」，APP ID `6917624484363315056`，包名 `online.anwaning.privatedocs.native`，版本 0.1.0，构建号 1，手机，arm64-v8a，兼容 API 14。
- C3 未签名 HAP `PrivateDocs-0.1.0-arm64-unsigned.hap`，15,894,575 字节，SHA-256 `1aca93a1cd02a660138c089686d7df6d63d1105753496e2bfd95483427555103`。已重算 SHA-256，读回 ZIP CRC、清单、ArkTS 字节码及两份 AArch64 ELF，确认清单无请求权限。C3 原件继续在原目录独立保存。
- C3 构建证据包含 18 份记录，确认官方商业 SDK 全量构建成功且构建时没有签名配置。C3 恢复包重算 SHA-256 `99804b532e779f51674538ba58bc0f456c4209b54a8375b629128c831374ca37`，其 7 项载荷逐项回读验证。

## 工具与存储

- 华为 Linux x64 CLI `26.0.1.450`、商业 SDK `26.0.1.130`。官方 ZIP 已重新核验为 2,950,052,161 字节，SHA-256 `a884ba67162d1678a352fbe4eddb233042953429b5bd93802232e0feeb2022c3`。本机只提取 `hap-sign-tool.jar`，12,676,810 字节，SHA-256 `ba6db1f9b9a254391bc4dedeacbeb599a95475777e6bdd79d752f4d6f1bb0353`。 [华为官方下载中心](https://developer.huawei.com/consumer/cn/download/command-line-tools-for-hmos)
- C 盘是健康 NTFS，D 盘为 exFAT，仍有 Dirty 标记。签名工作区独立于 Git，NTFS 权限仅授予当前用户与 LocalSystem。调试签名材料存入 `keys`，签名输出存入 `artifacts`。
- Windows x64 便携 Eclipse Temurin `21.0.13.1+2` 已验证。下载 ZIP 49,108,427 字节，SHA-256 `e15ee1e54a5a3b38027a09cedfa87bc3348d7dd3ce50866dd3d9671d7fffc6c1`，解压逻辑大小 151,851,243 字节。JRE、下载缓存和华为 JAR 的临时逻辑峰值约 203.7 MiB。清理本轮下载缓存后，保留的工具约 156.9 MiB。 [Adoptium 官方来源](https://adoptium.net/installation/ci-scripts/)
- Windows 实测 `java -version`、`keytool -genkeypair -help`、`keytool -certreq -help`、华为 `hap-sign-tool` 版本 `1.0.0` 及帮助均可运行。`verify-app` 对 C3 未签名对照返回 `No Hap Signing Block`，随后重新计算原包 SHA-256 一致。华为 `sign-app` 提供 `-pwdInputMode 1`，后续可使用本机交互输入密码。

## 所有者操作

1. 在本机运行 `C4-Generate-Debug-CSR.cmd`。`keytool` 使用 EC `secp256r1`、`SHA256withECDSA` 和 PKCS#12。调试密钥别名为 `wn-003-privatedocs-hmos-debug`。密码仅在本机 `keytool` 的隐藏提示中输入，保存在所有者控制的密码管理器中。已存在的密钥库将保留。 [华为命令行规范](https://developer.huawei.com/consumer/en/doc/harmonyos-guides/ide-command-line-building-app/)
2. 在华为开发者中心进入开发者管理的证书页面，先查看是否已有与该 CSR 匹配的有效调试证书。如需申请，选择调试证书并上传 `WN-003-PrivateDocs-Debug.csr`。建议证书名称 `WN-003-PrivateDocs-Debug`。将华为下载的 `.cer` 保存至 `keys`。 [申请调试证书](https://developer.huawei.com/consumer/cn/doc/app/agc-help-add-debugcert-0000001914263178/)
3. 在官方云调试页面确认免费额度、目标普通直板手机、系统版本及实际调试设备授权路径。若该设备支持官方 UDID 注册，将其注册后为该应用、该证书和该设备创建调试 Profile，建议名称 `WN-003-PrivateDocs-CloudDebug`。将 `.p7b` 保存至 `keys`。若实际云平台无法授权，记录阻塞并释放设备。 [云调试应用限制](https://developer.huawei.com/consumer/cn/doc/app/agc-help-clouddebug-restriction-0000002289516741/) · [注册调试设备](https://developer.huawei.com/consumer/cn/doc/App/agc-help-add-device-0000001946142249/) · [调试 Profile](https://developer.huawei.com/consumer/cn/doc/App/agc-help-debug-profile-0000002248181278/)

调试密钥库与正式发行密钥分开保管。所有者可将调试 `.p12`、调试证书和 Profile 另存到其控制的加密备份介质。普通交付恢复包只包含安装包、源码及脱敏证据，设备授权数据和签名私钥继续留在受保护目录。

## 当前检查点

`C4_A_SIGNING_ENVIRONMENT_READY`。所有者已通过本机密钥工具生成 `WN-003-PrivateDocs-Debug.p12` 和 `WN-003-PrivateDocs-Debug.csr`。CSR 为 538 字节，SHA-256 `dd05c7860ea858dd2ce236fb1143b707fe93a4bb2d2f334652155ea7a3b5f165`。已独立验证 PKCS#10 请求自身签名、EC `secp256r1` 公钥和 `SHA256withECDSA` 签名算法，并复核密钥文件和 CSR 的 NTFS 访问权限。密钥密码继续由所有者保管。

## 调试证书与设备授权

- 华为 `WN-003-PrivateDocs-Debug.cer` 已读回，文件 SHA-256 `3245ebfc54d835b242630d210739bb85764f37368be3bbc75b27915235f5c35b`。证书含三层链，叶证书指明 `Development` 用途，扩展用途为 Code Signing。叶证书 SHA-256 为 `cf2485fa5a80e063831535cf399c14800b535697f1c0e09dd2a50c0b792bb8f6`，其公钥与 C4-A 的 CSR 一致。
- 叶证书有效期为北京时间 2026-12-16 09:10:28 至 2027-12-16 09:10:28。使用 OpenSSL 严格核验证书链、签发签名及有效期，链为 Huawei CBG Developer Relations CA G2 → Huawei CBG Root CA G2。受信根的字节与公开的鸿蒙根证书核对，SHA-256 为 `df21a3c09f7954579305f85c64f80cad86f79853ee3a887c1dec95d218df3a37`。 [根证书参考](https://tech.meituan.com/2025/01/06/OpenHarmony.html)
- 从证书的分发点获取了签发 CA 和根 CA 的 CRL，校验其签名和时间窗口。完整链吊销检查通过，叶证书及中间证书均未被列入吊销名单。
- 云调试当前官方文档支持已签名的 Debug HAP。测试需在 `隐私文档` 项目确认免费真机和调试设备授权。若实际会话提供设备注册或其他正式授权方式，应在冻结包名和调试证书下完成，再下载 Profile。实际账号额度、机型和云设备授权尚待所有者确认。 [云调试应用限制](https://developer.huawei.com/consumer/cn/doc/app/agc-help-clouddebug-restriction-0000002289516741/) · [调试设备申请](https://developer.huawei.com/consumer/cn/doc/App/agc-help-clouddebug-applyequip-0000002254916518/)

首次 Mate 90（`HLS-AL00`，HarmonyOS `7.0.0.115`，`arm64-v8a`）会话的设备详情只显示机型和系统参数。所有者随后在新开的 Mate 90 Pro 会话中，通过华为云调试「控制参数 → Shell 脚本」执行 `bm get -u`，已实际取得当前实例的 UDID。手动注册表单需要提交该实例标识，再在调试 Profile 中选中该设备。重新连接时应核对实际实例标识。本文不记录完整标识。 [注册调试设备](https://developer.huawei.com/consumer/cn/doc/App/agc-help-add-device-0000001946142249/) · [云调试上传指引](https://developer.huawei.com/consumer/cn/doc/App/agc-help-clouddebug-debugapp-0000002289629821/)

`C4_B_DEBUG_CERTIFICATE_AND_PROFILE_READY`。所有者下载的 Huawei Debug Profile 由 `HOS Profile Management Debug` 签发，华为 `verify-profile` 和以华为根 CA 为信任锚的独立 CMS 验签均通过。APP ID 为 `6917624484363315056`，包名 `online.anwaning.privatedocs.native`，内含已核验的调试叶证书和一个授权设备。将设备值与华为云调试截图的本地识别结果核对，一致为本次 Mate 90 Pro 实例。Profile 有效期为北京时间 2026-12-16 09:10:28 至 2027-12-16 09:10:28，正常应用权限级别，无受限 ACL 或额外权限。Profile SHA-256 为 `803cd7fd78f9985d3cffbc1b26edb778ee721d27512041238b17e0dc1b602d70`。

## 本地签名与独立验包

`C4_C_SIGNED_HAP_VERIFIED`。复用冻结的 C3 未签名 HAP，使用华为 CLI `26.0.1.450` 中的 `hap-sign-tool` `1.0.0` 在 Windows 本地以 `SHA256withECDSA` 签名。所有者在 `-pwdInputMode 1` 的本机隐藏提示中输入密码。签名采用调试证书、华为签发的调试 Profile、兼容 API 14，并开启代码签名。未重新构建 HAP。

华为 `verify-app` 实际通过，提取出的 Profile 与输入文件逐字节一致，签名证书与已核验的调试叶证书一致，证书链通过 OpenSSL 独立核验。签名前后的 27 个原始 ZIP 成员内容逐字节一致，唯一新增成员为华为签名工具生成的 `.pages.info` 代码签名元数据。ZIP CRC、ArkTS 字节码、两份 AArch64 库、包名、0.1.0 版本、构建号 1、手机设备类型及无应用请求权限均通过读回核对。 [华为签名验包指引](https://developer.huawei.com/consumer/cn/doc/app/agc-help-cert-faq-0000002329508280/)

| 产物 | 大小（字节） | SHA-256 |
| --- | ---: | --- |
| `PrivateDocs-0.1.0-arm64-unsigned.hap` | 15,894,575 | `1aca93a1cd02a660138c089686d7df6d63d1105753496e2bfd95483427555103` |
| `PrivateDocs-0.1.0-arm64-debug-signed.hap` | 16,074,290 | `cb7b36734e3425fcecf8a1e14652b022a1949b61683b99ef6017ff154e487392` |

当前状态为 `C4_SIGNED_HAP_READY`。请在匹配本次 Profile 的 Mate 90 Pro 实例中上传签名包，先验收安装和启动，再执行工作台及 P0 功能用例。云设备重连后须先核对实例标识。
