# 进度与验收

最后更新：2026-11-02

## 1. 阶段状态

| 阶段 | 内容 | 状态 | 证据 |
|---|---|---|---|
| P0 | Flutter 3.47.9、Android SDK 37、JDK 21 | ✅ | `flutter doctor`、debug 构建 |
| P1 | Android-only 工程、包名、Manifest、依赖 | ✅ | `com.tessera.authenticator`，compileSdk 37 / minSdk 26 / targetSdk 36 |
| P2 | TOTP 引擎 + RFC 4226/6238 全向量 | ✅ | `test/unit/totp_engine_test.dart` 27 项声明、含官方向量 |
| P3 | 主密钥、AES-256-GCM、Secret、日志 | ✅ | `key_manager_test`、`secret_cipher_test`、`secure_logger_test` |
| P4 | Drift、加密仓储、Vault、重复检测、排序 | ✅ | `account_repository_test`（含数据库无明文断言） |
| P5 | otpauth 解析、扫码/相册、手动添加、预览 | ✅ | `otpauth_uri_test`（38）、`add_account_test`（9） |
| P6 | 首页、卡片、详情/编辑、设置、关于、双语、深色 | ✅ | 各 Widget 测试，analyze 0 issues |
| P7 | 生物识别、锁定状态机、生命周期、隐私遮罩、FLAG_SECURE | ✅ | `biometric_service_test`、Widget 锁定相关测试、原生 `MainActivity` |
| P8 | 加密备份与恢复 | ✅ | `backup_codec_test`（42）、`backup_service_test`（19）、UI 测试 |
| P9 | 全量测试、资源/安全审计、集成测试 | ✅ | `flutter test` 511 通过；集成测试在 emulator-5554 通过；`dependency_validator` 仅剩 sqlite3（native assets） |
| P10 | 签名、Release APK/AAB、模拟器验收、报告 | ✅ | APK/AAB 已构建、签名校验通过、release 安装启动；离线与前后台验证完成 |
| P11 | iOS 工程（追加：Bundle ID、权限、原生安全通道、图标、SPM） | 🟡 | 源码与静态检查完成；本机无 Xcode / iOS SDK / 签名身份，未编译、未运行 |
| P12 | 1.1：P0 正确性修复 + 主题令牌 + 首页/详情/设置/备份 UI 精修 | ✅ | 新增回归测试；`flutter analyze` 0 issues；511 项测试通过；release 构建与模拟器冒烟通过 |

## 2. 自动验证结果

| 项目 | 结果 |
|---|---|
| `flutter analyze` | **0 issues** |
| `flutter test` | **511 passed**（0 skipped，约 16–18 秒） |
| Unit 测试 | Base32、TOTP、otpauth、加密、密钥、仓储、时间/SNTP、备份、平台服务、设置 |
| Widget 测试 | 主题、账户卡、首页、添加、详情/编辑、设置、关于、备份、恢复 |
| 源码扫描 | `lib/` 无 `print`/`debugPrint`，无 TODO/FIXME/占位文案 |
| 依赖审计 | `dependency_validator` 无必须处理的未使用运行时依赖 |
| iOS 静态检查 | `plutil -lint Info.plist` / `project.pbxproj` OK；`swiftc -parse` OK；storyboard `xmllint` OK |
| iOS 编译 | ❌ 未执行：本机无 Xcode、iOS SDK、签名身份（`flutter build ios` 停在工具链检查） |

## 3. 构建结果

| 产物 | 路径 | SHA-256 |
|---|---|---|
| Universal APK | `dist/tessera-1.1.0-release.apk` | `f9df362350b0d40b5af09124f06816188257319d5b16e9ad2590de3c4015c61f` |
| arm64 APK | `dist/tessera-1.1.0-arm64.apk` | `d648e9e74a72212f6f66fccaaba3cf0da521c08dceb695c2ad7826a2c4df9fc5` |
| AAB | `dist/tessera-1.1.0-release.aab` | `df8fccda7ace54033b516631a3e4c7c5fa60472ef465e008bb796010782b9a62` |
| iOS | 无产物 | 未编译；`ios/` 源码与配置已完成 |

（`dist/SHA256SUMS.txt` 为权威清单；最终格式重建后如哈希变化，以该文件为准。）

签名：`apksigner verify` 通过，V2 签名证书 `CN=Tessera Demo`，SHA-256
`19b2376629e5afc6615a9379b5c6a26def4a3d1176363bd407a92c62ec0cd732`。

> 该证书是本地演示密钥，发布前必须替换。

## 4. 模拟器验收

设备：`emulator-5554`，Android 14 / API 34 / arm64。

| 检查项 | 结果 |
|---|---|
| 安装 release APK 并启动 | ✅ 安装成功；进程存活（PID 8556）；无 FATAL |
| 首页空态、添加、验证码、删除 | ✅ `integration_test/app_flow_test.dart` 通过（添加 → 显示 6 位码 → 删除 → 空态） |
| 搜索、排序、复制 | ✅ Widget 测试覆盖（模拟器受 `FLAG_SECURE` 限制无法用 uiautomator 读取文本） |
| 前后台切换 | ✅ HOME 后重新启动回到前台，进程保持存活，无崩溃 |
| 自动锁/生物识别 | 🟡 状态机与 UI 已由测试覆盖；模拟器无已录入生物特征，未做真机解锁验证 |
| 离线出码 | ✅ 关闭 Wi-Fi 与移动数据后冷启动，进程存活，无 FATAL |
| 数据库无明文 | ✅ debug 包：账户行只有 50B 密文 + 12B nonce + 16B tag + 2×32B HMAC；DB/WAL/SharedPreferences 中 `Example`、`alice`、Base32 密钥、解码密钥、`otpauth` 均为 0 次 |
| SNTP | ✅ 模拟器联网时成功同步 `time.cloudflare.com`，偏移 583 ms |
| 截屏保护 | ✅ `dumpsys window` 显示窗口标志 `SECURE`；`screencap` 输出为空 |

**本机没有物理 Android 设备，也没有 Xcode / iOS 工具链。** 模拟器与真机行为可能不同；
iOS 工程未编译、未签名、未运行。本报告不会把模拟器结果或静态检查表述为 iOS 通过。

## 5. 验收对照

| # | 标准 | 结果 |
|---|---|---|
| 1 | Android 编译 | ✅ Release APK + arm64 APK + AAB |
| 2 | iOS 编译 | 🟡 源码/配置完成（Bundle ID、iOS 15、SPM、权限、图标、原生安全通道）；本机无 Xcode，未编译/未签名/未运行 |
| 3 | RFC 6238 向量 | ✅ 全向量单测 |
| 4 | 多账户 TOTP | ✅ 单测 + 集成测试；SHA1/256/512、不同位数/周期 |
| 5 | 二维码扫描 | 🟡 解析、相册、权限/错误 UI 已实现并测试；真实相机未在模拟器验证 |
| 6 | 手动添加 | ✅ 单测 + 集成测试 |
| 7 | CRUD / 搜索 / 排序 | ✅ 单测 + Widget + 集成测试 |
| 8 | 安全存储 | ✅ 加密测试 + 数据库逐字节断言；设备检查见上 |
| 9 | 生物识别 | 🟡 代码、配置、Fake 状态机测试齐全；模拟器无真实生物识别 |
| 10 | 前后台锁定 | 🟡 状态机、后台时长、隐私遮罩已测试，模拟器前后台切换验证不崩溃；无真实生物识别，未验证真机解锁流程 |
| 11 | 倒计时同步 | ✅ 单 Ticker + 时间步刷新测试 |
| 12 | 离线 | ✅ SNTP 失败回退与离线出码测试 |
| 13 | 备份 | 🟡 格式/密码/完整性/无明文测试与 UI 测试通过；模拟器未实际操作系统文件选择器 |
| 14 | 恢复 | 🟡 预览/策略/回滚/错密码测试与 UI 测试通过；模拟器未实际操作系统文件选择器 |
| 15 | 单元测试 | ✅ 511 项 unit + widget 全部通过 |
| 16 | Widget 测试 | ✅ 覆盖首页、详情、设置、备份/恢复、无障碍与 2.0× 字体 |
| 17 | analyze | ✅ 0 issues |
| 18 | Release 构建 | ✅ 已签名、已校验 |
| 19 | 无未实现核心功能 | ✅ 无 TODO/占位；非目标见 README |
| 20 | 无高危安全问题 | ✅ 见 `SECURITY.md` 与残余风险 |

## 6. 残余风险

1. 无物理设备：真实相机、生物识别、Keystore、剪贴板与截屏保护未在真机验证。
2. iOS 未编译：`ios/` 已配置并通过静态检查，但需要 Xcode 才能构建；没有 `.app` / `.ipa`。
3. 演示签名密钥需替换（Android）。
4. root/注入设备上的内存读取不在防护范围。
5. 剪贴板自动清空受系统限制，无法保证成功。
6. 备份密码强度依赖用户，弱密码可被离线暴力破解。
7. SNTP 依赖网络与 UDP 123；被拦截时状态显示失败，但验证码仍可用。
