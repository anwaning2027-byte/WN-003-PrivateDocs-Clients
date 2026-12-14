# WN-003-PrivateDocs-Clients

晚宁共创计划 #003 的三个原生客户端候选源码。工程标识见 [平台标识基线](docs/PLATFORM-IDENTIFIERS.md)。当前内核固定为 7c182411c4e09fca2dc3f287ed9d4b3eb638828f，C ABI 1.0。

- UI-0 设计见 [基线](docs/UI0-BASELINE.md)，UI-1 见 [冻结原型](prototypes/ui1/README.md)和 [SHA-256 清单](docs/UI1-FREEZE.sha256)。
- 启用公开内核子模块：`git submodule update --init --recursive`。禁止将子模块追踪到上游最新提交。
- iOS／Android／HarmonyOS NEXT 工程分别位于 apps/。详见 [三端构建指引](docs/BUILD.md)、[接入契约](docs/INTEGRATION.md)、[测试向量](shared/TEST-VECTORS.md)、[C1 验收报告](docs/C1-RESULTS.md)和 [C2 构建报告](docs/C2-RESULTS.md)。Android 导入与遮挡复测见 [导入记录](docs/ANDROID-IMPORT-RETEST.md)和 [C3-003 冻结记录](docs/C3-003.md)。HarmonyOS NEXT 开发及构建状态见 [专项报告](docs/C3-HARMONY-NEXT.md)。
- 客户端和 UI-1 原型的第一方源码及文档采用 [MIT 许可证](LICENSE)。内核子模块及第三方依赖、字体、图标和 ICC 资源适用各自的许可声明。
