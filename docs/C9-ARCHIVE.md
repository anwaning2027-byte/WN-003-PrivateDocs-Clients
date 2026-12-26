# C9 归档与恢复

- 产品源码及 [历史未签名归档](https://github.com/anwaning2027-byte/WN-003-PrivateDocs-Clients/releases/tag/wn003-harmonyos-0.1.3-build4) 标签均为 daad26b6a01a2f5708a226b67760e2d1c2d02247。0.1.3（4），同一包名、同一发行证书，手机与平板各自构建。未据此声明商店通过或真机验收。
- 源码包 ade91a25908ef835014ba82b2d5c3402abd215e40b566683a2f2165171c35ecf。固定内核和头文件见 scripts/c9/linux/preflight.py。下载两份未签名 ZIP 后先对照 SHA256SUMS.txt，解压再按 APP-SHA256SUMS.txt 核对。公开 6 项及私有 4 项附件已逐项下载核对，恢复时实际运行 05 验签，原始 HAP、Profile、指纹、架构、版本、设备、权限及 CRC 均通过。私有原始输入、两代工具包、正式 APP 和日志按资产库同名 Release 恢复。禁止公开这些恢复包。
- 初版不能假设 ssh-keyscan 第一行就是公钥。现场工作版只接受唯一非注释 ED25519 行，按控制台 SHA256 指纹比对后严格连接。现场与初版文件差异仅 windows/run.py 和校验清单。未找到 SDK 地址校验单独修改的现场证据。归档后脚本增加 HTTPS 主机、指定 CLI 文件名和 URL 编码检查，测试见 windows/test_transport.py。适配后的脚本未再次云构建。
- C8 最终构建 02 的原始未签名附件已按原标签另存，早期 01 来自不同提交，单独私有留存。远端旧签名附件不在本轮删除范围内。
