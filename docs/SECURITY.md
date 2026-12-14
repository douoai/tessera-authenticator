# 安全设计

本文描述 Tessera 的威胁模型、密码学选择、Secret 生命周期、平台加固、已知限制与审计
清单。任何改动如果削弱以下保证，都应被拒绝。

## 1. 资产与威胁模型

**受保护资产**

1. TOTP Secret（最敏感）。
2. 账户元数据（issuer、账户名）——敏感度低于 Secret，但仍属于隐私。
3. 生成中的验证码（一次性，但泄露即可被冒用）。
4. 主密钥与加密备份密码。

**攻击者能力（考虑）**

- 拿到设备但未解锁：读取应用私有目录、备份、最近任务缩略图、剪贴板。
- 拿到已解锁设备：短暂接触、肩窥、截屏/录屏、任务切换预览。
- 恶意或损坏的备份文件：超大文件、错误 KDF 参数、篡改密文、降级版本。
- 应用自身缺陷：日志泄露、错误信息回显、状态泄漏、认证失败后仍渲染验证码。
- 依赖供应链：第三方包引入遥测或网络上传。

**不在范围内**

- 已 root 且攻击者能实时注入进程、读取内存或绕过 Keystore 的设备。
- 操作系统级键盘记录、恶意无障碍服务、屏幕录制硬件。
- 用户主动把验证码或备份密码告诉他人。
- 服务器端（本项目没有服务器）。

## 2. 主密钥与本地加密

- 首次启动用 `Random.secure()` 生成 **32 字节** 主密钥，Base64 后写入
  `flutter_secure_storage`（Android 上由 Keystore 保护的加密存储）。
- 同时写入 `HMAC-SHA256(masterKey, "tessera-key-check-v1")` 作为完整性校验值。启动时
  重算并比较；不一致则进入 `RecoveryScreen`，不会尝试用错误密钥解密。
- `AndroidOptions(resetOnError: false)`：Keystore 临时错误绝不会静默删除主密钥。
- iOS 使用 `IOSOptions(accessibility: first_unlock_this_device, synchronizable: false)`：
  首次解锁后可读、仅限本机、不参与 iCloud Keychain 同步。
- 不硬编码密钥，不派生自设备 ID，不写入日志或数据库。

**每条账户记录**：

- 明文载荷 = `formatVersion | algorithm | digits | reserved | period | t0 |
  issuerLen | accountLen | secretLen | issuer UTF-8 | account UTF-8 | secret bytes`。
- 使用 **AES-256-GCM**，随机 96-bit nonce，16 字节 tag。
- AAD = `"tessera/account/v1|<recordId>|<keyVersion>"`。把记录移动到另一行、篡改 ID 或
  降级 keyVersion 都会导致认证失败。
- 数据库只保存 `payload / nonce / mac / key_version` 与用于查重的 HMAC 列，不保存明文
  issuer、账户名或 Secret。
- SQLite 开启 `PRAGMA secure_delete = ON`，删除行时覆盖旧内容（尽力而为）。
- `android:allowBackup="false"`、`fullBackupContent=false`、`dataExtractionRules` 排除
  全部域，避免云备份/设备迁移带走密文与密钥。

## 3. Secret 生命周期

```
输入 → SecretBytes（Uint8List，可清零）
     → SecretDraftStore（TTL 10 分钟，最多 8 条）
     → 加密后 zeroize
     → 解密后只存在于 SecretVault
     → 锁定/删除时 zeroize
```

- `SecretBytes.toString()` 只输出长度；`zeroize()` 覆盖字节并标记。
- BLoC State、Widget 字段、路由参数只允许出现 `draftId` 或 `AccountSummary`。
- 手动输入的 `TextEditingController` 是不可避免的瞬态：输入框默认遮蔽、关闭自动更正/
  联想/智能标点/自动填充；提交给 UseCase 后立即清空；页面销毁时再次清空。
- 预览页的验证码由数据层基于 draft 生成，UI 不接触 Secret。

## 4. 认证与锁定

- `local_auth` 3.0.2，Android 使用 `BiometricPrompt`；`MainActivity` 继承
  `FlutterFragmentActivity`。
- 默认允许设备 PIN/密码回退；设置中可开启“仅生物识别”。认证失败、取消、锁定、未录入
  生物特征时，`AuthStatus` 保持/回到 `locked`，`HomeScreen` 不会构建。
- 开启“仅生物识别”前必须完成一次 `biometricOnly: true` 的真实认证；恢复前台时会复核
  可用性，若生物特征被移除或不可用，自动将开关关闭并持久化，避免永久锁死。
- 锁定状态机：`initializing → locked → unlocked`；任何异常进入 `failed`，只显示恢复
  页面。绝不出现“认证失败但仍显示验证码”的路径。
- 启动锁定：`lockEnabled` 为真时，`initialize()` 不调用 `vault.unlock()`。
- 后台锁定：`onHidden` 记录单调时钟时间点；`onResume` 用单调时长与阈值比较。立即模式
  在 `onHidden` 时直接 `lockNow()`。
- 设置中开启锁、关闭锁、修改“仅生物识别”、清除数据，都要求当场认证。
- `AuthCubit` 不保存 Secret，只保存状态枚举、可用性与错误类型。

## 5. 屏幕与剪贴板

- Android `FLAG_SECURE` 默认开启：`MainActivity.onCreate` 先置位，之后由 Dart 通过
  `MethodChannel("com.tessera.authenticator/security")` 的 `setSecure` 调整。开启后
  系统截屏、录屏与最近任务缩略图均为空白。
- iOS 没有公开的截图阻止 API。`AppDelegate` 在应用进入后台/任务切换器时同步加不透明
  遮罩，并在 `UIScreen.capturedDidChangeNotification`（录屏、AirPlay）时显示同一遮罩；
  Dart 侧仍负责锁定状态。设置页在 iOS 上明确说明“不能阻止系统截图”。
- 应用隐藏/暂停时立即显示 `PrivacyShield` 覆盖层，覆盖任务切换预览；恢复后根据自动锁
  策略决定是否解锁。
- 复制验证码默认在 30 秒后尽力清空剪贴板（`ClipboardServiceImpl`）。关闭“自动清空”
  设置后，调用方传入明确的 `autoClear: false`，不会再隐式清空。Android 10+ 限制后台
  剪贴板访问，清空可能失败；失败不会影响验证码生成，也不会记录内容。
- 复制内容仅限验证码，不复制 Secret 或 otpauth URI。

## 6. 日志

- 统一使用 `SecureLogger`。字段名包含 `secret`、`token`、`password`、`uri`、`otpauth`
  等时值会被替换为 `[redacted]`；错误只记录稳定 code。
- 禁止 `print` / `debugPrint` 输出敏感数据。发布前通过源码扫描检查。
- 不接入任何分析、崩溃上报或广告 SDK。

## 7. 网络

- 主 Manifest 仅声明 `CAMERA` 与 `INTERNET`。
- `INTERNET` 只用于 **可选 SNTP**（UDP 123）：`UdpSntpTransport` 通过
  `RawDatagramSocket` 向配置的 NTP 服务器发送 48 字节请求并读取时间戳。不上传任何
  账户、Secret、验证码或使用数据。
- 没有 HTTP 客户端、没有 WebView、没有遥测端点。`usesCleartextTraffic="false"`。
- 离线时 SNTP 失败会回退到缓存的 offset 或本地时钟，验证码仍可生成。

## 8. 加密备份

**文件结构（format v1）**

```json
{
  "magic": "TESSERA-BACKUP",
  "formatVersion": 1,
  "createdAt": "...",
  "appVersion": "...",
  "kdf": {"type":"argon2id","salt":"...","memoryKiB":19456,
          "iterations":2,"parallelism":1,"keyLength":32},
  "cipher": {"type":"aes-256-gcm","nonce":"..."},
  "ciphertext": "...",
  "tag": "...",
  "checksum": "sha256(ciphertext || tag)"
}
```

- 密码策略：UTF-8 至少 8 字节；密码字节在派生后清零。
- KDF：Argon2id，OWASP 基线 19 MiB / t=2 / p=1；文件头参数在读取时严格限制在
  8 MiB–256 MiB、1–10 次、1–4 路，防止恶意文件造成资源耗尽。
- 加密：AES-256-GCM；AAD 绑定 magic、版本、KDF 参数、salt、nonce 的规范化 JSON，
  任何头部篡改都会失败。
- 完整性：先校验 `checksum`，再解密；校验失败报“文件损坏”，不区分“密码错误”。
- 大小上限 16 MiB；KDF 与加解密在独立 isolate 中执行。
- 明文载荷带 `TBA1` magic 与逐字段长度校验，解析失败即拒绝。
- 恢复使用 opaque token + 内存暂存；UI 只看到预览（数量、重复数、账户标签）。导入在
  单事务中完成，失败整体回滚；取消/离开会丢弃 token。
- **备份文件从不包含明文 Secret 或明文 issuer/账户名。**

## 9. 失败模式

| 场景 | 行为 |
|---|---|
| 主密钥缺失 | `RecoveryScreen`，提供导入备份或清除数据；不生成验证码 |
| 主密钥校验失败 | 同上；不会尝试解密旧数据 |
| 生物识别失败/取消 | 保持锁定，显示本地化原因 |
| 生物识别锁定 | 保持锁定，提示使用设备凭据或稍后再试 |
| 数据库损坏 | 错误横幅/恢复页面；不伪造验证码 |
| 备份密码错误 | 明确提示；不泄露任何明文 |
| 备份被篡改 | 报损坏；不导入任何账户 |
| 时间回拨 | 使用单调时钟投影，标记 `deviceClockSuspect` |
| SNTP 不可达 | 状态 `failed` 或 `cached`；验证码照常生成 |

## 10. 残余风险（如实列出）

1. **无物理设备 / iOS 未编译**：Android 侧仅在模拟器与单元测试中验证；iOS 工程已完成
   静态配置与 Swift 语法检查，但本机没有 Xcode，未编译、未签名、未运行。两边都不等于
   真机结果。
2. **root/注入**：已 root 或被调试注入的设备上，内存中的明文 Secret 可被读取。
3. **剪贴板清理不保证成功**：受 Android 后台限制；其他应用可能在 30 秒内读取。
4. **屏幕保护可被用户关闭**：设置允许关闭 `FLAG_SECURE`；Android 关闭后截屏与任务预览
   可见；iOS 无法阻止硬件截图，只能遮蔽应用宣布的录屏与后台快照。
5. **备份密码强度依赖用户**：仅强制 8 字节；弱密码可被离线暴力破解。Argon2id 提高
   成本但不消除风险。
6. **演示签名密钥**：仓库/交付中的 release keystore 仅用于本地验证，发布前必须替换；
   否则他人可用同一密钥签名更新包。
7. **系统时间被篡改**：应用能检测回拨并优先使用单调时钟，但无法阻止用户在应用启动前
   设定错误时间；SNTP 可缓解。
8. **调试构建**：debug/profile Manifest 含 `INTERNET` 用于 Flutter 工具连接；release
   Manifest 仅保留上述用途。

## 11. 安全检查清单

- [x] Secret 不进入 BLoC State / Widget 字段 / 路由参数
- [x] Secret 不进入日志；错误只输出 code
- [x] 主密钥随机生成、Keystore 保护、无硬编码
- [x] 每条记录 AES-256-GCM + AAD 绑定 ID/版本
- [x] 数据库无明文 issuer/账户名/Secret（测试逐字节断言）
- [x] 认证失败保持锁定，不渲染验证码
- [x] 启动锁 / 后台恢复锁 / 自动锁 / 隐私遮罩
- [x] `FLAG_SECURE` 默认开启
- [x] iOS Keychain 设备专属、不同步 iCloud；任务切换/录屏遮罩
- [x] 剪贴板尽力自动清空
- [x] 备份 Argon2id + AES-GCM + 完整性校验 + 版本 + 事务回滚
- [x] 备份文件无明文 Secret
- [x] `allowBackup=false` 与数据提取规则
- [x] 无分析/遥测/HTTP 客户端
