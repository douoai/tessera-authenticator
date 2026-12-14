# iOS 构建与验证

## 当前状态

`ios/` 工程已完整加入仓库，包括 Runner、Xcode 工程、Swift Package Manager 配置、
AppIcon、启动图、`Info.plist` 权限与原生屏幕保护通道。

**但是本机没有 Xcode、iOS SDK、CocoaPods 或 Apple 签名身份，因此 iOS 版本尚未编译、
未签名、未在任何模拟器或真机运行。** 这不是“已通过但未写报告”，而是确实无法在本机产出
`.app` / `.ipa`。已完成的静态验证见文末。

## 工程配置

| 项目 | 值 |
|---|---|
| Bundle ID | `com.tessera.authenticator`（RunnerTests 为 `.RunnerTests`） |
| 显示名称 | Tessera |
| 部署目标 | iOS 15.0 |
| 版本 | 来自 `pubspec.yaml`（`1.1.0+2`） |
| 依赖管理 | Swift Package Manager（无 Podfile） |
| 本地化 | `en`、`zh-Hans`（`CFBundleLocalizations`） |
| 图标 | `ios/Runner/Assets.xcassets/AppIcon.appiconset`（由 `assets/icon/app_icon.png` 生成） |
| 启动图 | `LaunchImage`（品牌环形标志），动态深浅色背景 |
| 方向 | iPhone 竖屏 + 左右横屏；iPad 四方向 |

工程使用 Flutter 3.47 的 UIScene 生命周期：`AppDelegate` 负责插件注册与安全通道，
`SceneDelegate` 继承 `FlutterSceneDelegate`。

当前所有 iOS 插件（mobile_scanner、local_auth_darwin、flutter_secure_storage_darwin、
file_picker_darwin、share_plus、package_info_plus）均提供 `Package.swift`，因此正常
情况下不需要 CocoaPods。若以后加入仅支持 CocoaPods 的插件，Flutter 会要求安装
CocoaPods 并生成 `Podfile`。

## Info.plist 权限

| Key | 用途 |
|---|---|
| `NSCameraUsageDescription` | 仅用于扫描 `otpauth://` 二维码 |
| `NSPhotoLibraryUsageDescription` | 从用户选择的照片中识别二维码 |
| `NSFaceIDUsageDescription` | Face ID 解锁验证码 |
| `ITSAppUsesNonExemptEncryption` | `false`，仅使用标准加密算法 |

权限提示文案目前为英文；应用界面本身跟随系统语言显示中文或英文。

## 屏幕保护行为

- **Android**：`MainActivity` 在 `onCreate` 中立即设置 `FLAG_SECURE`，Dart 端可通关闭。
- **iOS**：Apple 没有公开 API 可以阻止用户按下硬件键截图。当前实现为：
  - 应用进入后台 / 任务切换器时，原生层同步加一层不透明隐私遮罩（避免快照泄露）；
  - `UIScreen.capturedDidChangeNotification` 触发时（录屏、AirPlay 等）显示同一遮罩；
  - 遮罩移除由 `didBecomeActive` 驱动，解锁状态仍由 Dart 的锁定状态机决定。
  - 设置页在 iOS 上显示“屏幕保护”，并明确说明 iOS 不允许应用阻止系统截图。

MethodChannel 名称与方法与 Android 完全一致：
`com.tessera.authenticator/security` → `setSecure { enabled: bool }`。

## Keychain

主密钥写入 Keychain 时使用：

```dart
IOSOptions(
  accessibility: KeychainAccessibility.first_unlock_this_device,
  synchronizable: false,
)
```

含义：首次解锁后可读、仅限本机、不参与 iCloud Keychain 同步。卸载应用会删除 Keychain
条目；重新安装后旧数据库将无法解密，这是预期行为。

## 构建步骤（需要 Xcode）

```bash
# 1. 安装 Xcode 26 或更新版本，然后：
sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer
sudo xcodebuild -runFirstLaunch
sudo xcodebuild -license accept

# 2. 解析依赖并生成 iOS 插件注册
cd tessera_authenticator
~/development/flutter/bin/flutter pub get

# 3. 用 Xcode 打开工作区（不是 .xcodeproj）
open ios/Runner.xcworkspace
```

在 Xcode 中：

1. 选择 `Runner` target → `Signing & Capabilities`；
2. 选择你的 Team，必要时把 Bundle Identifier 改成你团队下唯一的 ID；
3. 连接真机或选择模拟器，先跑一次 Debug。

命令行构建：

```bash
# 真机 Release（需要签名）
flutter build ios --release

# 生成可上传 App Store Connect 的 archive
flutter build ipa --release

# 只验证编译、不签名（仍需要完整 Xcode 与 iOS SDK）
flutter build ios --release --no-codesign
```

模拟器（Apple Silicon）：

```bash
flutter run -d "iPhone 16"
```

## 测试

主机侧的 511 项单元/Widget 测试与平台无关，已全部通过。iOS 专属验证需要 Xcode：

```bash
# 在已启动的模拟器或真机上执行端到端流程
flutter test integration_test/app_flow_test.dart -d <device-id>
```

建议在真机上手动检查：

- 首次启动安全引导与 Face ID 注册；
- 相机扫码（真机才有摄像头）；
- 相册二维码识别；
- 备份导出到“文件”App，再导入恢复；
- 任务切换器快照是否被遮罩；
- 录屏时验证码是否被遮罩；
- 卸载重装后旧数据无法解密（预期）。

## 已知限制

1. 本机未编译、未签名、未运行，iOS 兼容性需在 Xcode 下首次构建时确认。
2. iOS 无法阻止硬件截图，只能遮蔽录屏与任务切换快照。
3. 权限提示文案为英文。
4. 未配置 App Groups、iCloud、Keychain 共享或推送；这些均属非目标。
5. 没有 iOS 归档产物；`dist/` 中只有 Android APK/AAB。
6. iOS 的后台计时依赖系统生命周期；自动锁定按单调时钟计算，与 Android 行为一致。

## 本机已完成的静态检查

```text
flutter analyze --fatal-infos        No issues found!
flutter test                         511 passed
xcrun swiftc -parse AppDelegate.swift SceneDelegate.swift   通过（仅语法）
plutil -lint ios/Runner/Info.plist   OK
plutil -lint project.pbxproj         OK
xmllint LaunchScreen/Main storyboard OK
```

`flutter build ios --release --no-codesign` 在本机的停止点是
`Application not configured for iOS`，原因是 Flutter 需要 Xcode 读取
`PRODUCT_BUNDLE_IDENTIFIER` 构建设置；安装 Xcode 后即可继续。这不是工程配置错误。
