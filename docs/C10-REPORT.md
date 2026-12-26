# 隐私文档 C10 通用构建包交接

**C10_BUILD_KIT_READY**。0.1.4（5）为候选，AGC 版本占用及合包限制来自所有者确认，未独立登录。C9 手机和平板同包名、同发布证书。保持 online.anwaning.privatedocs.native、原发布证书指纹、Profile 配置及图标。商店是否允许此次升级仍以实际结果为准。

## 基线和范围

- 产品 64ff3c031cbb72629c51b9755e2a5ee1e82d66d7。单一 default 产品、entry 模块、phone + tablet，ARM64。折叠与悬停沿用窗口状态。未增加 requestPermissions。
- 固定 Rust MIT 0.1.0 和 C ABI 1.0，提交 7c182411c4e09fca2dc3f287ed9d4b3eb638828f。未修改共享桥、内核、Android、iOS、官网或高分辨率限制。
- 首页突出选图，编辑器在窄窗底部和宽窗侧边安排工具，可折叠参数，增加选区色板、缩放及原图对比反馈。PDF 列表提供预览、调序、页面设置，批量与导出按可用空间排列。保留 C8 隐私与折叠逻辑、C9 取消选择和导出状态处理。
- 继承 C9 主机公钥解析、指纹锁定、下载来源检查、断点续传和本地签名。禁用分设备改写清单。01 至 05 只接受一个通用目标，未签名和签名后均核对 pack.info 两层与 entry-default.hap 的设备集合、版本、权限、Release、架构、CRC。原始 APP 与本地签名产物逐项比对，证书和 Profile 单独核验。

## 自动化回归

| 检查 | 本轮结果 |
|---|---|
| node --test scripts/check_harmony_host.mjs | 22/22。含 9 组窗口与姿态输入（含折返），面板展开/收起、选区、小框拖移、缩放、编辑状态和运行中任务标志、PDF 顺序、取消与失败。主机替身不证明系统窗口生命周期。 |
| python scripts/check_c1.py | 固定核心、资源、标识、Schema、桥接符号通过。补全 Button 子组件语法投影后 45 份源码通用语法检查通过，不含商业 SDK 类型检查。 |
| python scripts/check-release-icons.py | 三端既有图标检查通过。 |
| 既有同基线本机 Rust 测试程序 | 30 项通过，默认忽略的 3 项另行执行通过，PDF 探针按 2 页运行，非新编译的鸿蒙库实测。 |
| python scripts/c10/windows/test_transport.py | 两组通过。SSH 注释、错误指纹、多条记录、下载主机与文件名校验。PowerShell、Bash、Python 脚本语法通过。 |
| python scripts/test_c10_release.py | 合成元数据夹具 17 种组合通过。另读 C9 两份真实 APP，原设备匹配，指定 universal 均被拒绝。 |
| 归档 | 实际解压、清单、201 项输入、645 个 AArch64 ELF 成员、CMake 和 ABI 检查通过。临时副本删除头文件后正确阻断。私库 ZIP 与清单重新下载比对后解压，01 -CheckOnly 通过。 |

## 校验清单

~~~text
0e3a1c2de81c9d130a6a96135701eb667f7c5ef5e0504ded743a1a4684c85bad  WN-003-C10-BUILD-KIT.zip
e95b7e234c4debd40586a2d86ed4715699801ae6ceadbf4a4dd720c12eee3e21  sources/source-with-core.tar.gz
b35e95c95c981d97f86d40f9b5fb681f850f9cc19b98e4e260b8cb3781967c84  INPUT-MANIFEST.txt
27eb4e71d57e78e8cf825dbe122a1f10c0437baa48403809feda4c0ede72d92c  wanning_privatedocs.h
7d59608f66048e159c05f22e96521642f448c6b8ce8d2c46d538ed9e1455aeff  libwanning_privatedocs.a
~~~

## 待执行

私有资产库按 wn003-c10-build-kit-014-05 恢复 ZIP 与清单。按[构建说明](../scripts/c10/README.md)使用独立环境，执行 01 至 05 并保存实际输出、日志和摘要。该操作由所有者后续执行。本轮没有 C10 实体 APP、实际设备声明读回、签名或真机结论。不得将工具包当作市场安装包。对同一签名文件完成[真机及升级验证](../scripts/c10/docs/DEVICE-ACCEPTANCE.md)，再评估[商店素材](../scripts/c10/docs/STORE-MATERIALS.md)。恢复细节见[恢复指南](../scripts/c10/docs/RECOVERY.md)。
