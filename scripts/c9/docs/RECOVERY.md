# C9 接续
产品提交 daad26b6a01a2f5708a226b67760e2d1c2d02247，内核 7c182411c4e09fca2dc3f287ed9d4b3eb638828f。源码包 sources/source-with-core.tar.gz，交付物 WN-003-C9-BUILD-KIT.zip 位于本机 work/C9。详见 README.md。
已通过本机状态测试 18 项、既有 C8 Rust 程序 30 项，3 项忽略。尚未云构建、签名、真机测试或发行归档。恢复时先在解压目录执行 pwsh -File ./windows/01-upload.ps1 -CheckOnly。
Android MainActivity.kt 356 行先 releaseEditor 再选图，Store.kt 105、224–226、235 行取消后可能丢失原会话，登记待办，尚未在 Android 复现。没有改动 Rust、共享代码、Android、iOS 或官网，C9 不要求重建 Android。日后单独授权修复 Android 客户端后再构建、签名及验收，不自动替换官网 APK。
