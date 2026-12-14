# AGENTS.md

本文件面向在此仓库中工作的编码代理与开发者。违反“安全”一节的改动应被直接拒绝。

## 项目事实

- 纯本地 Android / iOS TOTP 验证器；无账号、无云、无分析。Android 的 `INTERNET` 权限
  仅用于可选 SNTP 对时（UDP 123），不得新增任何 HTTP/数据上报。
- Flutter 3.47.9 / Dart 3.13.7；BLoC + Clean Architecture；Drift；AES-256-GCM。
- 源码入口：`lib/main.dart` → `bootstrap.dart` → `app.dart` → `AppGate`。
- iOS 目标在 `ios/`，使用 Swift Package Manager；原生安全通道位于
  `ios/Runner/AppDelegate.swift`，其通道名与方法必须与
  `lib/core/platform/screen_security_impl.dart` 保持一致。修改 iOS 配置后同步更新
  `docs/IOS.md`。

## 常用命令

```bash
export ANDROID_HOME=/opt/homebrew/share/android-commandlinetools
export PATH="$HOME/development/flutter/bin:$ANDROID_HOME/platform-tools:$PATH"

flutter pub get
flutter gen-l10n
dart format lib test tool
flutter analyze
flutter test
flutter test test/widget/home_screen_test.dart
flutter build apk --debug
```

修改 Drift 表后运行：

```bash
dart run build_runner build --delete-conflicting-outputs
```

修改 ARB 后运行 `flutter gen-l10n`；生成文件位于 `lib/l10n/generated/`，不要手改。

## 安全红线（必须保持）

1. Secret 不得进入 BLoC State、Widget 字段、日志、剪贴板以外的任何输出、备份明文或
   网络请求。只允许存在于：
   - `SecretVault` / `SecretDraftStore`（数据层，可清零）；
   - 手动录入时短暂的 `TextEditingController`（离开即清空）；
   - `otpauth` 解析过程中的 `SecretBytes`（用完立即 `dispose()`）。
2. 不得添加 `print`、`debugPrint`、`log` 输出 Secret、otpauth URI、密码或密文。
   统一使用 `SecureLogger`。
3. 不得硬编码主密钥、备份密码或 KDF 盐。
4. 认证失败、取消、密钥缺失时保持锁定，**绝不渲染验证码**。
5. 数据库行只允许密文、nonce、tag、HMAC 与元数据；不得为调试方便新增明文列。
6. 新增依赖必须说明用途；不得引入联网遥测、广告或分析 SDK。

## 分层规则

- `presentation` 只依赖 `domain` 接口与自身的 Cubit/UI 状态；不得直接访问 Drift 或
  `flutter_secure_storage`。
- `domain` 不 import Flutter、Drift、平台插件。
- `data` 实现 `domain` 接口；加密与备份 KDF 只在数据层执行。
- 所有依赖经 `AppDependencies` 注入；测试使用 `test/helpers/test_harness.dart` 中的
  Fake 平台服务。

## 时间与刷新

- 全应用只有一个 `TimeSource` Ticker（250 ms）。
- 验证码与环形倒计时必须来自同一个 `TimeSample`。
- 只有时间步变化时才重新生成验证码；禁止为每个账户创建 Timer。
- 新增页面若需要动态时间，订阅 `deps.timeSource.ticks`，并在 dispose 时取消。

## UI 约定

- 所有用户可见文本走 `AppLocalizations`（en/zh 同步添加）；不得只加英文。
- 深/浅色都要可用；文字缩放 2.0× 不得溢出。
- 验证码使用等宽 tabular figures 与固定槽位，刷新时不允许布局跳动。
- 不提交占位按钮、空实现或“敬请期待”。

## 测试约定

- 不得删除、跳过或弱化测试来换取绿色。
- 新增行为必须有对应测试；安全相关分支（错误密码、篡改、锁定、重复）必须覆盖。
- Widget 测试使用 `TestHarness`，不要 `pumpAndSettle` 等待全局 Ticker；用 `pump()`，
  并在 `tearDown` 中卸载组件、`await harness.dispose()`。
- 提交前至少执行：`dart format`、`flutter analyze`、相关 `flutter test`。

## 提交与产物

- 不提交 `android/key.properties`、`*.jks`、`*.keystore`、构建产物或 `dist/` 中的大文件
  （除非用户明确要求交付）。
- 演示签名密钥必须标注“仅供本地验证，发布前替换”。
