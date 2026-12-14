# Tessera

[![CI](https://github.com/douoai/tessera-authenticator/actions/workflows/ci.yml/badge.svg)](https://github.com/douoai/tessera-authenticator/actions/workflows/ci.yml)
[![License: Apache-2.0](https://img.shields.io/badge/License-Apache_2.0-blue.svg)](LICENSE)

Tessera 是一个**完全本地、离线、无账号**的 Android / iOS TOTP 验证器。它只做一件事：把
`otpauth://totp` 密钥安全地保存在设备上，并持续生成正确的动态验证码。

- 包名 / Bundle ID：`com.tessera.authenticator`
- 版本：`1.1.0+2`
- 平台：Android（minSdk 26 / targetSdk 36 / compileSdk 37）、iOS 15.0+
- 技术栈：Flutter 3.47.9、Dart 3.13.7、BLoC、Drift、AES-256-GCM、Argon2id

> `ios/` 工程已包含在仓库中，但尚未在 Xcode 下编译、签名或在模拟器/真机运行。
> 构建步骤见 [docs/IOS.md](docs/IOS.md)。

## 功能

- **RFC 6238 TOTP**：SHA-1 / SHA-256 / SHA-512，6 / 7 / 8 位，自定义周期与 T0，保留
  前导零；使用 RFC 4226 附录 D 与 RFC 6238 全部官方测试向量验证。
- **账户管理**：二维码扫描（相机 + 相册）、手动密钥录入、添加前实时预览、多账户、
  搜索、自定义排序、拖拽重排、编辑、删除、重复账户/重复密钥检测、点击复制。
- **安全存储**：主密钥随机生成并放入 Android Keystore 或 iOS Keychain 支持的
  `flutter_secure_storage`；每条账户记录以 AES-256-GCM 加密，AAD 绑定记录 ID 与密钥
  版本；数据库中不出现明文 issuer、账户名或 Secret。
- **应用锁**：Face ID / Touch ID / 指纹或设备 PIN/密码回退，可切换“仅生物识别”；
  启动锁定、后台恢复锁定、立即/30 秒/1 分钟/5 分钟/从不自动锁定。
- **防泄露**：Android 默认 `FLAG_SECURE` 防截屏；iOS 在最近任务与录屏时显示隐私遮罩；
  复制验证码后 30 秒尽力清空剪贴板、日志脱敏、认证失败绝不显示验证码。
- **统一时间源**：SNTP（UDP 123，多服务器、最小 RTT）+ 单调时钟锚点 + 设备时钟回拨
  检测；离线时使用缓存的本地偏移；单一时钟 Ticker 同时驱动所有账户的验证码与环形
  倒计时，切换时间步时统一刷新。
- **加密备份**：Argon2id（19 MiB / t=2 / p=1）+ AES-256-GCM，文件头包含版本与 KDF
  参数，AAD 绑定规范化头部，先校验 SHA-256 再解密；恢复支持预览、跳过/覆盖重复项、
  单事务回滚。
- **界面**：Material 3 原创配色、深/浅色、中/英双语、手机单列 / 宽屏双列、动态字体
  （2.0× 不溢出）、刷新时验证码区域不跳动。
- **明确非目标**：HOTP、账号体系、云同步、Push、短信、Microsoft 无密码登录、
  `otpauth` 深链、联网抓取服务商图标、遥测/分析。

## 快速开始

环境要求：Flutter 3.47.9、JDK 21、Android SDK（platform 36/37 与 build-tools 36/37）。
请确保 `flutter` 在 `PATH` 中，并已设置 `ANDROID_HOME`。iOS 构建额外需要 Xcode 26+；
本仓库使用 Swift Package Manager，不需要 CocoaPods。

```bash
flutter pub get
flutter gen-l10n
flutter analyze
flutter test
flutter build apk --debug
```

Release 构建需要 `android/key.properties`（格式见 `docs/DEVELOPMENT.md`）。仓库不提交
任何真实签名密钥。

## 目录

```
lib/
├─ core/        错误类型、Base32、SecretBytes、日志脱敏、时间/SNTP、平台能力封装
├─ domain/      实体、otpauth 解析、TOTP 引擎、仓储接口、UseCase
├─ data/        Drift 数据库、主密钥、AES-GCM、SecretVault/DraftStore、仓储与备份实现
└─ presentation/主题、l10n、锁定、首页、账户、添加、设置、备份、共享组件
test/           unit + widget 测试
docs/           架构、安全、数据库、开发、测试、变更与进度
tool/           图标生成等开发脚本
```

## 安全边界（摘要）

- Secret 只存在于 `SecretVault` / `SecretDraftStore`（数据层）和手动录入时短暂的
  `TextEditingController` 中；**从不进入 BLoC State、Widget 字段、日志或网络**。
- 主密钥不硬编码，首次启动随机生成；认证失败或密钥缺失时应用保持锁定并给出恢复路径。
- 应用仅申请相机权限；Android 额外申请 `INTERNET`，只用于可选的 SNTP（UDP 123）对时。
  不上传任何账户、Secret 或使用数据，验证码生成完全离线。
- 备份文件只包含密文与 KDF 参数，不含明文 Secret。

完整威胁模型与残余风险见 [docs/SECURITY.md](docs/SECURITY.md)。

## 安全披露

本项目**未经过第三方安全审计**，不提供任何担保。安全问题请使用 GitHub 的私密漏洞报告
（仓库 **Security** → **Report a vulnerability**），不要开公开 issue；详见
[SECURITY.md](SECURITY.md)。

## 文档

- [架构](docs/ARCHITECTURE.md)
- [安全设计](docs/SECURITY.md)
- [数据库与加密载荷](docs/DATABASE.md)
- [开发与构建](docs/DEVELOPMENT.md)
- [iOS 构建](docs/IOS.md)
- [测试](docs/TESTING.md)
- [变更记录](docs/CHANGELOG.md)
- [进度与验收](docs/PROGRESS.md)
- [安全策略](SECURITY.md)
- [贡献指南](CONTRIBUTING.md)
- [AGENTS.md](AGENTS.md)

## 验证状态

已在 Android 模拟器（`emulator-5554`，Android 14 / API 34 / arm64）与 release 构建上
验证。维护环境**没有物理 Android 设备，也没有 Xcode / iOS 工具链**，因此真机生物识别、
真实相机扫码与 iOS 编译均未验证；模拟器结果不会被表述为真机结果。iOS 工程完成了静态
配置与 Swift 语法检查，但尚未生成可安装的 `.app` / `.ipa`。详见 `docs/PROGRESS.md`。

## 许可证

以 **Apache License 2.0** 发布，见 [LICENSE](LICENSE)。

Tessera 的名称与图标不随代码许可证授权。分发修改版时请更换应用名称与图标，避免与
上游混淆。
