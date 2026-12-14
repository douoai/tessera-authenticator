# 架构

## 1. 总览

Tessera 采用四层 Clean Architecture，依赖方向始终向内：

```
presentation  ──依赖──▶  domain  ◀──实现──  data
      │                    ▲                │
      └──── AppDependencies（组合根）────────┘
```

- `domain`：纯 Dart。实体、值对象、TOTP 引擎、仓储/服务接口、UseCase。不 import
  Flutter、Drift 或平台插件。
- `data`：实现 domain 接口。Drift 数据库、主密钥、AES-GCM、SecretVault、
  SecretDraftStore、备份编解码与事务恢复。
- `core`：跨层基础设施。错误类型、Base32、`SecretBytes`、日志脱敏、SNTP/TimeSource、
  生物识别/屏幕保护/剪贴板封装。
- `presentation`：Flutter UI 与 Cubit。只读取 domain 类型与自身状态，不直接触碰
  SQLite 或 `flutter_secure_storage`。

组合根是 `lib/app_dependencies.dart`。`lib/bootstrap.dart` 在启动时创建全部单例：
数据库 → KeyManager → SecretVault → 仓储 → 备份服务 → TimeSource → 平台服务，最后交给
`TesseraApp`。UI 通过 `AppScope.of(context).dependencies` 获取这些对象；Bloc 由
`TesseraApp` 创建并在整个进程生命周期内复用。

## 2. 启动与解锁

```
main()
 └─ bootstrapDependencies()
     ├─ openAppDatabase()
     ├─ SettingsRepositoryImpl.load()
     ├─ KeyManager.initialize()        // 读取/生成 32 字节主密钥
     ├─ SecretVault（此时未 unlock）
     ├─ TimeSource.initialize()        // 读取缓存的 SNTP offset
     └─ appVersion
 └─ TesseraApp
     └─ AppGate
         ├─ AuthCubit.initialize()
         │   ├─ lockEnabled? → status=locked，vault 保持锁定
         │   └─ 否则 → vault.unlock() → status=unlocked
         └─ 根据状态渲染：
             initializing → SplashScreen
             failed       → RecoveryScreen（密钥缺失/损坏的恢复路径）
             locked       → LockScreen（认证成功才 unlock）
             unlocked     → SecuritySetupScreen（首次引导）或 HomeScreen
```

`AuthCubit` 的状态机只有 `initializing / locked / unlocked / failed` 四态。认证失败时
状态回到 `locked`（不是 `unlocked`），因此 `HomeScreen` 不会被构建，验证码不可能出现。
`AccountsCubit` 在 `HomeScreen.initState` 才启动；锁定后 `AuthCubit` 触发导航栈回退到根
路由，`HomeScreen.dispose` 停止 Ticker 并清空状态。

应用生命周期由 `AppGate` 中的 `AppLifecycleListener` 处理：

- `onHide/onPause` → `AuthCubit.onHidden()`：立即打开隐私遮罩；若自动锁定为“立即”，
  立刻 `lockNow()`；否则记录单调时钟时间点。
- `onResume` → `AuthCubit.onResumed()`：关闭遮罩，用单调时钟计算后台时长；超过阈值则
  锁定。随后若时间偏移超过 6 小时未同步，后台触发一次 SNTP 同步。

## 3. Secret 边界

```
QR/手动输入
   │  SecretBytes（可清零）
   ▼
PrepareAccountUseCase
   │  SecretDraftStore.store() → 返回 draftId
   ▼
PendingAccount { draftId, issuer, accountName, config }   ← 只进入 BLoC State
   │
   ▼
AccountRepositoryImpl.addFromDraft()
   │  take(draftId) → SecretBytes
   │  AccountPayloadCodec.encode(issuer, name, config, secret)
   │  SecretCipher.encrypt(AAD = "tessera/account/v1|<id>|<keyVersion>")
   │  zeroize(secret)
   ▼
SQLite：payload / nonce / mac / key_version / HMAC 列
```

- `SecretVault` 是解锁后唯一持有明文 Secret 的长期对象；`secretFor(id)` 返回内部
  `SecretBytes` 的视图，调用方不得长期保存。
- `SecretDraftStore` 有 10 分钟 TTL、最多 8 条；淘汰/过期时清零。
- 编辑替换密钥走同样的 draft 流程；`AccountEdit.replacementDraftId` 只含 ID。
- `SecretBytes.toString()` 只输出长度，`zeroize()` 后可检测。
- 仓储生成验证码时直接使用 Vault 中的秘密，Cubit 只收到 `String` 验证码。

## 4. 时间与验证码刷新

`TimeSource` 是唯一时间权威：

- 单调时钟锚点 + 墙钟：每次采样计算有效 UTC；墙钟与单调投影偏差超过 2 分钟时，以单调
  投影为准并标记 `deviceClockSuspect`。
- SNTP：多服务器、取最小 RTT、校验 LI/mode/stratum/transmit timestamp；结果缓存到
  `settings` 表。离线时状态变为 `failed`，继续使用上次 offset（`cached`）。
- `startTicking()` 才创建单个 250 ms `Timer.periodic`；`stopTicking()` 取消。
- `TimeSample` 同时提供 `counterFor`、`secondsRemainingFor`、`remainingFractionFor`。

`AccountsCubit`：

1. 订阅 `timeSource.ticks`，`start()` 时启动 Ticker。
2. 每个采样先更新 `sample`（驱动环形进度），并比较每个账户的 counter step。
3. 只有 step 变化才调用 `repository.generateCodes`；并发保护 `_refreshingCodes`，并用
   generation 丢弃过期异步结果。
4. 账户为空时只更新 sample，不生成验证码。
5. `stop()` 取消订阅、停止 Ticker、清空 codes。

不存在“每账户一个 Timer”的实现。

## 5. 添加账户流程

```
AddAccountSheet
 ├─ ScanScreen
 │   └─ mobile_scanner → rawValue → PrepareAccountUseCase.fromUri()
 └─ ManualEntryScreen
     └─ 表单 → PrepareAccountUseCase.fromManual()
             ↓
AccountPreviewScreen（PendingAccount + 实时验证码预览）
     ├─ assertNotDuplicate(draftId, issuer, name)
     ├─ AccountsCubit.addAccount(pending)
     └─ 成功：popUntil first；取消：discardSecretDraft(draftId)
```

- 预览验证码来自 `PreviewDraftCodeUseCase` + 共享 `timeSource.ticks`，不新建 Timer。
- 重复检测有两层：`identity_hmac`（规范化 issuer + 账户名）与 `secret_hmac`（同一
  密钥）。仓储在插入时再次校验，避免 UI 绕过。
- 扫码错误分类：非 otpauth、HOTP、缺 secret、非法 Base32、位数/周期/T0 越界、标签过长
  等，均有独立本地化文案。

## 6. 加密备份

```
CreateBackupUseCase
 └─ Export accounts (SecretBytes, 仅数据层)
     └─ BackupServiceImpl (isolate)
         ├─ Argon2id(password, salt) → 32B key
         ├─ AES-256-GCM(header AAD)
         └─ 文件 = magic | version | header JSON | nonce | ciphertext | tag | checksum
```

恢复分两步：

1. `inspectBackup(bytes, password)`：限制 16 MiB；解析头、校验版本与 KDF 边界、先校验
   checksum，再解密；结果放入 `PendingRestoreStore`，返回不含秘密的预览 + opaque token。
2. `restoreBackup(token, strategy)`：用户选择跳过/覆盖后，仓储在单事务中导入；失败整体
   回滚；成功后 token 失效。

UI 只处理 token 与预览，永远不接触备份明文。

## 7. 状态管理

| Cubit | 职责 | 是否含 Secret |
|---|---|---|
| `SettingsCubit` | 设置持久化、主题/语言、屏幕保护应用 | 否 |
| `AuthCubit` | 锁定状态机、生物识别、自动锁、隐私遮罩 | 否 |
| `AccountsCubit` | 账户摘要、验证码、时间采样、搜索/排序 | 否（只有摘要与代码） |
| `AddAccountCubit` | 添加流程的 PendingAccount、忙碌/错误 | 否 |

## 8. 错误处理

`core/error/app_exception.dart` 定义 sealed `AppException`，每个异常带稳定 `code`。
`presentation/shared/error_text.dart` 与 `auth_error_text.dart` 将 code 映射为本地化
文案。仓储/服务层不抛裸 `Exception`；UI 不展示堆栈。日志只记录 code 与白名单字段。

## 9. 国际化与主题

- `l10n.yaml`：ARB 源在 `lib/presentation/l10n/`，生成到 `lib/l10n/generated/`。
- 支持 `en`、`zh`；默认跟随系统，可在设置中强制。
- `AppTheme.light()/dark()` 使用显式 Material 3 `ColorScheme` + `AppColors`
  ThemeExtension（含卡片 hairline 与倒计时轨道），并通过 `AppSpacing` / `AppRadii`
  统一间距与圆角。
- 验证码统一由 `OtpCodeText` 按 `formatOtpCode` 分组渲染（等宽 tabular figures），
  不使用 `FittedBox` 缩小；倒计时环在放大字体时增大而不是压缩数字。
