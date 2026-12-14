# 贡献指南

感谢参与 Tessera。提交前请先读 [AGENTS.md](AGENTS.md) 与
[docs/SECURITY.md](docs/SECURITY.md)，安全红线不因贡献而放宽。

## 环境

- Flutter 3.47.9 / Dart 3.13.7
- JDK 21、Android SDK（platform 36/37）
- iOS 构建需要 Xcode 26+；本仓库使用 Swift Package Manager

```bash
export ANDROID_HOME=/opt/homebrew/share/android-commandlinetools
export PATH="$HOME/development/flutter/bin:$ANDROID_HOME/platform-tools:$PATH"

flutter pub get
flutter gen-l10n
```

## 提交前必须执行

```bash
dart format lib test tool
flutter analyze
flutter test
```

涉及 Drift 表结构时：

```bash
dart run build_runner build --delete-conflicting-outputs
```

提交生成的 `lib/l10n/generated/` 与 `*.g.dart`，不要手改生成文件。

## 安全要求

- Secret 不得进入 BLoC State、Widget 字段、日志、备份明文或网络请求。
- 不得新增 `print` / `debugPrint` 输出敏感数据；使用 `SecureLogger`。
- 不得硬编码主密钥、备份密码或 KDF 盐。
- 数据库行只允许密文、nonce、tag、HMAC 与元数据。
- 新增依赖需在 PR 中说明用途；不得引入遥测、广告或分析 SDK。
- 不要提交 `android/key.properties`、`*.jks`、`*.keystore` 或 `dist/`。

## 测试

- 新行为必须有对应测试；不得删除、跳过或弱化测试来换取绿色。
- 安全相关分支（错误密码、篡改、锁定、重复）必须覆盖。
- Widget 测试使用 `test/helpers/test_harness.dart`，不要用 `pumpAndSettle`
  等待全局 Ticker。

## 本地化

所有用户可见文本走 `AppLocalizations`；新增文案必须同时更新 `en` 与 `zh`，
然后运行 `flutter gen-l10n`。

## PR

- 保持改动聚焦，说明动机、行为变化与测试结果。
- 不要混入无关格式化或重命名。
- 参与讨论即表示同意保持尊重、建设性和就事论事。
