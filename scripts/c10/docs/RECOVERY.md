# 恢复与交接

本包用于 0.1.4（5）。产品提交 3d02f889574c820426d6b9c8a3f2bfd6fe782ee9，内核 7c182411c4e09fca2dc3f287ed9d4b3eb638828f（MIT 0.1.0，C ABI 1.0）。沿用 C9 应用身份，单一 entry / default，无额外应用权限。请勿在已签名文件上改设备声明或改变签名身份。

1. 从私有资产库 wn003-c10-build-kit-014-05 同时下载最新 ZIP 和外部 SHA256SUMS.txt，放在同一目录。外部清单用于核对 ZIP，内部清单用于核对解压后的内容。从原始 ZIP 解压，运行 README 第一步。SHA256SUMS.txt 校验工具和源归档，INPUT-MANIFEST.txt 覆盖源归档内容。sources/source-with-core.tar.gz 已含 Rust 子模块、C ABI 头文件和 ARM64 库。SDK 另从官方获取。不要在包内混用旧脚本。
2. 如需重建工具包，检出客户端交接提交并执行 git submodule update --init --recursive。从 C9 私有恢复归档中的源输入提取 artifacts/ohos/arm64-v8a/libwanning_privatedocs.a，或用已有同哈希文件。仓库根目录执行下列命令，目标目录使用新目录。

~~~powershell
python -B scripts/c10/package.py "$HOME/Documents/Wanning/HarmonyOS/WN-003/Build/libwanning_privatedocs-7c182411c4-arm64.a" "$HOME/C10-Recovered"
~~~

3. 本地恢复原有鸿蒙平台发行证书、密钥库、项目 Profile 及签名工具，配置只存本地。续跑沿用同一个 RunId、主机和工作区，保留 .part 及已下载的校验清单。在解压后的包目录执行 README 的 03 至 05。换主机须重新核对主机指纹，另起 RunId，不能冒充原构建。
4. 保留 runs 下的 sources、INPUT-MANIFEST.txt、SHA256SUMS.txt、output、Signed、LocalVerify。仅在可信本机保存签名配置及敏感证据。签名件、完整输入与必要证据走私有归档，下载后重验哈希与 05。不得将 SDK、临时链接、口令或私钥上传。
5. 真机验证失败时停止发行。C9 原件及身份可从既有私有归档按标签 wn003-harmonyos-0.1.3-build4 回读。低构建号不能假定可降级安装。Android 取消选图后状态风险仍为独立待办。

本地从源码重建工具包后，先独立比对交接报告的 ZIP 摘要。若压缩工具版本不同导致字节变化，应对比内部清单和源码摘要，未核清差异前不要上传。仅当下载的 ZIP 与对应外部清单位于同目录时，直接执行 README 首组命令。
