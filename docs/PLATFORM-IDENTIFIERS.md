# #003 平台标识基线

生效日期 2026-12-15。此处记录所有者对 [UI-0 历史基线](UI0-BASELINE.md) 中平台包标识的补充决议。现行工程和后续签名使用下表。

| 平台 | 工程标识 | 配置来源 | 当前状态 |
| --- | --- | --- | --- |
| Android | online.anwaning.privatedocs | apps/android/app/build.gradle.kts 的 applicationId | 沿用 |
| iOS | online.anwaning.privatedocs | apps/ios 的 PRODUCT_BUNDLE_IDENTIFIER | 沿用 |
| HarmonyOS NEXT | online.anwaning.privatedocs.native | apps/harmonyos/AppScope/app.json5 的 bundleName | 所有者已提供登记信息，APP ID 为 `6917624484363315056` |

HarmonyOS NEXT 使用独立包标识。按照所有者提供的开发者中心约束，选择 native 作为后缀，避开 harmony、ohos 等保留段。后续在获准的构建环境配置 DevEco 签名时，以华为平台成功注册的包名为准，核对工程 bundleName、Provision Profile 和 HAP 的包名一致。若注册结果有变，提交所有者确认后更新工程与本表。 [华为包名配置](https://developer.huawei.com/consumer/en/doc/harmonyos-guides/application-component-configuration-stage/) · [华为签名包名核对](https://developer.huawei.com/consumer/en/doc/harmonyos-faqs-V2/faq-debugging-and-running-0000001122066466-V2/)

HarmonyOS NEXT 登记名称为「隐私文档」。手机与平板采用相同源码和独立 deviceTypes Release 构建；C5 平板云真机已由所有者确认无问题。当前 C7 候选包名不变，拟发 0.1.1／构建号 2，提交前仍须在 AppGallery Connect 核对版本登记与审核状态。签名前需核对 APP ID、Bundle Name 和对应 Profile。
