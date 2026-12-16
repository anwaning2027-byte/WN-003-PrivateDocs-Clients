# WN-003 · C4 鸿蒙真机验收收口

所有者在 C5 授权中确认 HarmonyOS NEXT 的真机 UI 与交互验证通过。C4 调试候选为 0.1.0／1，包名 `online.anwaning.privatedocs.native`，客户端构建基线 `5e435614c7b642e8976d5dc124e038ca79aedae6`，内核固定 `7c182411c4e09fca2dc3f287ed9d4b3eb638828f`，C ABI 1.0。

签名候选 HAP SHA-256 `cb7b36734e3425fcecf8a1e14652b022a1949b61683b99ef6017ff154e487392`。华为 `verify-app`、证书链、调试 Profile 匹配和签名前后 27 个原始成员逐项核验已通过。授权对象为云调试中的 Mate 90 Pro 实例。较早 Mate 90 会话记录的 `HLS-AL00` 和 `HarmonyOS 7.0.0.115` 仅属于较早会话。 [C4 签名记录](C4-HARMONYOS-SIGNING.md) · [包摘要](C4-SHA256SUMS.txt)

证据分级见 [H01–H24 验收矩阵](C4-HARMONYOS-DEVICE-TEST.md)。真机 P0 的逐项确认、测试会话截图、导出样本以及脱敏日志需要按实际获得情况归档。云设备详情和 Profile 设置阶段的截图只证明云端配置；签名 Profile 含设备标识，由受保护的本机目录保管。

本轮在 Windows 针对同一固定内核复跑了遮挡固化、源快照一致性、元数据清理、实际目标大小、PDF 独立读回、异常与取消回归。设备端仍需用合成样本验证导出至系统文件选择器后的实际字节、图片或 PDF 内的遮挡与元数据、拒绝和取消时是否产生残缺文件，以及使用后缓存在系统生命周期中的表现。云会话无法配合断网时，应保留离线实测项为待验证。
