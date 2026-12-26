# 隐私文档 C10 通用构建包交接

**C10_BUILD_KIT_READY**。0.1.4（5）为候选，AGC 版本占用及合包限制来自所有者确认，未独立登录。C9 手机和平板同包名、同发布证书。保持 online.anwaning.privatedocs.native、原发布证书指纹、Profile 配置及图标。商店是否允许此次升级仍以实际结果为准。

## 基线和范围

- 产品 3d02f889574c820426d6b9c8a3f2bfd6fe782ee9。单一 default 产品、entry 模块、phone + tablet，ARM64。折叠与悬停沿用窗口状态。未增加 requestPermissions。
- 固定 Rust MIT 0.1.0 和 C ABI 1.0，提交 7c182411c4e09fca2dc3f287ed9d4b3eb638828f。未修改共享桥、内核、Android、iOS、官网或高分辨率限制。
- 首页突出选图，编辑器在窄窗底部和宽窗侧边安排工具，可折叠参数，增加选区色板、缩放及原图对比反馈。PDF 列表提供预览、调序、页面设置，批量与导出按可用空间排列。保留 C8 隐私与折叠逻辑、C9 取消选择和导出状态处理。
- 继承 C9 主机公钥解析、指纹锁定、下载来源检查、断点续传和本地签名。禁用分设备改写清单。01 至 05 只接受一个通用目标，未签名和签名后均核对 pack.info 两层与 entry-default.hap 的设备集合、版本、权限、Release、架构、CRC。原始 APP 与本地签名产物逐项比对，证书和 Profile 单独核验。

## 参数面板精修

三种遮挡模式使用自绘示意图，实际结果仍以画布中的内核输出为准。色板提供勾选和读屏反馈。默认聚焦当前选区，可展开列表，精确坐标仅在需要时显示。输入超限时停用应用键。水印、压缩与格式使用同一段式选择控件，元数据区分自动清理范围与需要手动遮挡的信息。保留原布局与处理算法。

新包 17,257,357 字节。请使用新的解压目录 C10-R2 和运行编号 C10-014-05-02，避免混用前一版缓存。版本仍为 0.1.4（5），仅构建输入更新。以下结果为主机验证，图示渲染、色板触控、滚动联动与真机布局仍须在发行前复核。

## 自动化回归

| 检查 | 本轮结果 |
|---|---|
| node --test scripts/check_harmony_host.mjs | 26/26。新增遮挡模式与颜色、选区增删及边界、忙碌保护、水印日期和格式参数验证。含 9 组窗口与姿态输入（含折返），面板展开/收起、选区、小框拖移、缩放、编辑状态和运行中任务标志、PDF 顺序、取消与失败。主机替身不证明系统窗口生命周期。 |
| python scripts/check_c1.py | 固定核心、资源、标识、Schema、桥接符号通过。补全 Button 子组件语法投影后 45 份源码通用语法检查通过，不含商业 SDK 类型检查。 |
| python scripts/check-release-icons.py | 三端既有图标检查通过。 |
| 此前 C10 同基线 Rust 记录，本次未重跑 | 30 项通过，默认忽略的 3 项另行执行通过，PDF 探针按 2 页运行，非新编译的鸿蒙库实测。 |
| python scripts/c10/windows/test_transport.py | 两组通过。SSH 注释、错误指纹、多条记录、下载主机与文件名校验。PowerShell、Bash、Python 脚本语法通过。 |
| python scripts/test_c10_release.py | 合成元数据夹具 17 种组合通过。另读 C9 两份真实 APP，原设备匹配，指定 universal 均被拒绝。 |
| 归档 | 实际解压、清单、204 项输入、645 个 AArch64 ELF 成员、CMake 和 ABI 检查通过。临时副本删除头文件后正确阻断。私库 ZIP 与清单重新下载比对后解压，01 -CheckOnly 通过。 |

## 校验清单

~~~text
239143babab66740d2faf1515b65c1b8d89bcb3788640f7ebec8a01325335b82  WN-003-C10-BUILD-KIT.zip
8d172f69032e9b45d6f0c51d770db7f3ab7b6d4f93d3836cfd6b0aa5034bc7b1  sources/source-with-core.tar.gz
502ce3208a9b39d2e181a068d8ac0ba499ead7991f5b2e47e45628d11f5a8abd  INPUT-MANIFEST.txt
27eb4e71d57e78e8cf825dbe122a1f10c0437baa48403809feda4c0ede72d92c  wanning_privatedocs.h
7d59608f66048e159c05f22e96521642f448c6b8ce8d2c46d538ed9e1455aeff  libwanning_privatedocs.a
~~~

## 待执行

私有资产库按 wn003-c10-build-kit-014-05 恢复 ZIP 与清单。按[构建说明](../scripts/c10/README.md)使用独立环境，执行 01 至 05 并保存实际输出、日志和摘要。该操作由所有者后续执行。本轮没有 C10 实体 APP、实际设备声明读回、签名或真机结论。不得将工具包当作市场安装包。对同一签名文件完成[真机及升级验证](../scripts/c10/docs/DEVICE-ACCEPTANCE.md)，再评估[商店素材](../scripts/c10/docs/STORE-MATERIALS.md)。恢复细节见[恢复指南](../scripts/c10/docs/RECOVERY.md)。


## C10-R2 归档收尾（2026-12-27）

历史 BUILD_KIT_READY 状态已推进至 **C10_ARCHIVE_RESTORE_PASS**：[正式签名、双库归档和回读恢复记录](C10-ARCHIVE.md)。本轮不修改产品、签名身份或内核，真机及商店验收仍待完成。
