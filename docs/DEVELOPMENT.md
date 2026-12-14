# 开发与构建

## 1. 环境

| 组件 | 本机验证版本 |
|---|---|
| Flutter | 3.47.9（stable，`~/development/flutter`） |
| Dart | 3.13.7 |
| JDK | 21 |
| Gradle | 8.14.6（wrapper） |
| Android Gradle Plugin | 9.1.0 |
| Kotlin | 2.4.0 |
| Android SDK | platform 36 / 37，build-tools 36.1.0 / 37.0.0 |
| NDK | 28.2.13676358（sqlite3 native asset 构建需要） |
| 设备 | `emulator-5554`（Android 14 / API 34 / arm64） |
| iOS | 工程已包含；本机**无 Xcode / iOS SDK / 签名身份**，未编译 |

Android 与 iOS 共用同一套 Dart 代码。iOS 目标、权限、原生屏幕保护与构建步骤见
[docs/IOS.md](IOS.md)。

每次新终端执行：

```bash
export ANDROID_HOME=/opt/homebrew/share/android-commandlinetools
export PATH="$HOME/development/flutter/bin:$ANDROID_HOME/platform-tools:$PATH"
```

## 2. 首次构建

```bash
cd tessera_authenticator
flutter pub get
flutter gen-l10n
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test
flutter build apk --debug
```

`build_runner` 只在修改 Drift 表后需要重新执行；生成文件已提交，日常构建不需要。

依赖版本固定在 `pubspec.lock`。升级依赖前先阅读 CHANGELOG，并至少执行完整
`flutter analyze` 与 `flutter test`。

## 3. 代码生成

| 生成物 | 命令 | 源 |
|---|---|---|
| Drift 数据库代码 | `dart run build_runner build --delete-conflicting-outputs` | `lib/data/db/app_database.dart` |
| 本地化 | `flutter gen-l10n` | `lib/presentation/l10n/*.arb` |

规则：

- 修改 ARB 后必须同时更新 `app_en.arb` 与 `app_zh.arb`，否则生成文件与语言切换会不一致。
- `lib/l10n/generated/**` 与 `*.g.dart` 不手改。
- `analysis_options.yaml` 排除了生成目录。

## 4. 静态分析与格式

```bash
dart format lib test tool
flutter analyze
```

项目启用 `flutter_lints` 6 与严格类型检查（`strict-casts`、`strict-inference`、
`strict-raw-types`）。提交前要求 0 issues。

## 5. 测试

```bash
flutter test                      # 全部 unit + widget
flutter test test/unit            # 仅单元测试
flutter test test/widget          # 仅 Widget 测试
flutter test test/widget/home_screen_test.dart
flutter test --coverage           # 覆盖率（可选）
```

Widget 测试使用 `test/helpers/test_harness.dart`：真实 AES-GCM/Argon2id/Drift
（内存库）+ Fake 生物识别/屏幕保护/剪贴板/SNTP。不要 `pumpAndSettle` 等待全局
`TimeSource` Ticker；用 `tester.pump(Duration(...))`，并在结束时卸载组件、
`await harness.dispose()`。

集成测试（若设备在线）：

```bash
flutter test integration_test -d emulator-5554
```

## 6. 签名与 Release 构建

Release 构建会读取 `android/key.properties`；不存在时回退到 debug 签名（仅用于本地
验证，不能发布）。

`android/key.properties` 格式：

```properties
storePassword=...
keyPassword=...
keyAlias=tessera-upload
storeFile=signing/tessera-upload.jks
```

`storeFile` 相对于 `android/app/`。生成演示密钥：

```bash
mkdir -p android/app/signing
keytool -genkeypair -v \
  -keystore android/app/signing/tessera-upload.jks \
  -storetype PKCS12 -keyalg RSA -keysize 4096 -validity 10000 \
  -alias tessera-upload \
  -dname "CN=Tessera Demo, OU=Local Verification, O=Tessera, L=, S=, C=US"
```

然后写入 `android/key.properties`。**该密钥仅用于本地验证，发布前必须替换，且绝不能
提交到版本库。**

构建：

```bash
flutter build apk --release
flutter build apk --release --split-per-abi
flutter build appbundle --release
```

产物位置：

- `build/app/outputs/flutter-apk/app-release.apk`
- `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`
- `build/app/outputs/bundle/release/app-release.aab`

校验：

```bash
$ANDROID_HOME/build-tools/37.0.0/apksigner verify --print-certs \
  build/app/outputs/flutter-apk/app-release.apk
```

## 7. 安装与冒烟

```bash
adb -s emulator-5554 install -r build/app/outputs/flutter-apk/app-release.apk
adb -s emulator-5554 shell am start -n com.tessera.authenticator/.MainActivity
adb -s emulator-5554 logcat -c
adb -s emulator-5554 logcat | grep -i tessera
```

验证数据库不含明文（debug 包）：

```bash
adb shell run-as com.tessera.authenticator ls -l databases
adb shell run-as com.tessera.authenticator cat databases/tessera.sqlite | strings | \
  grep -i -E 'alice|example|1234567890' || echo "no plaintext markers"
```

## 8. iOS 构建

需要完整 Xcode 26+（命令行工具不够）。工程使用 Swift Package Manager，不需要
CocoaPods。

```bash
sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer
sudo xcodebuild -runFirstLaunch
flutter pub get
open ios/Runner.xcworkspace   # 在 Signing & Capabilities 选择 Team
flutter build ios --release   # 或 flutter build ipa --release
```

模拟器：

```bash
flutter run -d "iPhone 16"
flutter test integration_test/app_flow_test.dart -d <device-id>
```

Bundle ID 为 `com.tessera.authenticator`，如与你的团队冲突需在 Xcode 中修改。完整说明、
权限文案与 iOS 屏幕保护限制见 [IOS.md](IOS.md)。

## 9. 常见问题

**Q: `flutter pub get` 报 analyzer 版本冲突？**
`build_runner` 固定为 `2.16.1`，以兼容当前 `flutter_test` / `bloc_test` 的 analyzer
约束。不要随手升级。

**Q: 构建报 NDK 缺失？**
安装 `ndk;28.2.13676358`（Android Studio SDK Manager 或 `sdkmanager`）。`sqlite3`
使用 native assets，需要 NDK。

**Q: 测试挂起？**
确认 `AccountsCubit.stop()` 先同步 `timeSource.stopTicking()` 再 await 订阅取消；
Widget 测试不要等待周期性 Ticker。

**Q: 生物识别在模拟器不可用？**
模拟器可能没有注册指纹/面部。设置页会禁用锁开关；单元测试使用 Fake。不要把模拟器
结果当作真机验证。

**Q: 相机扫码在模拟器不可用？**
模拟器虚拟摄像头通常无法识别真实二维码。可先用手动录入/相册导入验证；真机相机路径
需在物理设备上验证。

**Q: 时间同步一直失败？**
离线、受限网络或 UDP 123 被拦截都会导致失败。验证码仍可用；可在设置中查看状态与上次
同步时间。应用需要 `INTERNET` 权限才能打开 UDP Socket。
