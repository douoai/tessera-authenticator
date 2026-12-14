// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appName => 'Tessera';

  @override
  String get actionCancel => '取消';

  @override
  String get actionClose => '关闭';

  @override
  String get actionClearSearch => '清除搜索';

  @override
  String get actionSave => '保存';

  @override
  String get actionDelete => '删除';

  @override
  String get actionDeletePermanently => '永久删除';

  @override
  String get actionEdit => '编辑';

  @override
  String get actionCopy => '复制';

  @override
  String get actionShowPassword => '显示密码';

  @override
  String get actionHidePassword => '隐藏密码';

  @override
  String get copyCodeDone => '已复制';

  @override
  String get actionOpenDetails => '打开详情';

  @override
  String get actionMoveUp => '上移';

  @override
  String get actionMoveDown => '下移';

  @override
  String reorderHandle(String title) {
    return '调整 $title 的顺序';
  }

  @override
  String get appLockedSemantics => 'Tessera 已锁定';

  @override
  String cardSemantics(String title, String digits) {
    return '$title 的验证码：$digits。点按打开详情';
  }

  @override
  String get actionRetry => '重试';

  @override
  String get actionBack => '返回';

  @override
  String get actionDone => '完成';

  @override
  String get actionContinue => '继续';

  @override
  String get actionNotNow => '稍后再说';

  @override
  String get actionEnable => '启用';

  @override
  String get actionSearch => '搜索';

  @override
  String get actionSettings => '设置';

  @override
  String get actionAddAccount => '添加账户';

  @override
  String get actionUnlock => '解锁';

  @override
  String get actionOpenSettings => '打开系统设置';

  @override
  String get actionSyncNow => '立即同步';

  @override
  String get actionChooseFile => '选择文件';

  @override
  String get actionChangeFile => '更换文件';

  @override
  String get restoreStepFile => '文件';

  @override
  String get restoreStepPassword => '密码';

  @override
  String get restoreStepImport => '导入';

  @override
  String get actionShare => '分享';

  @override
  String get actionSaveFile => '保存文件';

  @override
  String get actionStart => '开始';

  @override
  String get actionVerify => '验证';

  @override
  String get actionScanAgain => '重新扫描';

  @override
  String get actionChange => '更改';

  @override
  String get actionClearData => '清除全部数据';

  @override
  String get labelIssuer => '发行方';

  @override
  String get labelAccountName => '账户名称';

  @override
  String get labelAlgorithm => '算法';

  @override
  String get labelDigits => '位数';

  @override
  String get labelPeriod => '周期';

  @override
  String get labelT0 => 'T0';

  @override
  String get labelAddedAt => '添加时间';

  @override
  String get labelUpdatedAt => '更新时间';

  @override
  String get labelVersion => '版本';

  @override
  String get labelPassword => '密码';

  @override
  String get labelConfirmPassword => '确认密码';

  @override
  String labelAccounts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个账户',
      zero: '暂无账户',
    );
    return '$_temp0';
  }

  @override
  String labelSeconds(int seconds) {
    return '$seconds 秒';
  }

  @override
  String get labelSkip => '跳过';

  @override
  String labelSecondsRemaining(int seconds) {
    return '剩余 $seconds 秒';
  }

  @override
  String configDigitsChip(int count) {
    return '$count 位';
  }

  @override
  String get labelOverwrite => '覆盖';

  @override
  String get labelNever => '从不';

  @override
  String get copiedToClipboard => '验证码已复制';

  @override
  String get copiedToClipboardAutoClear => '验证码已复制 · 30 秒后清空剪贴板';

  @override
  String get codeUnavailable => '暂不可用';

  @override
  String get loading => '加载中…';

  @override
  String get unknownError => '出现错误';

  @override
  String get errorTitle => '出现错误';

  @override
  String get requiredField => '必填';

  @override
  String get passwordMinLength => '至少 8 个字符';

  @override
  String get passwordMismatch => '两次输入的密码不一致';

  @override
  String searchResults(int count) {
    return '结果：$count';
  }

  @override
  String get searchHint => '搜索发行方或账户';

  @override
  String get confirmDeleteTitle => '删除账户？';

  @override
  String get confirmDeleteBody => '此操作会从本机移除该账户及其密钥，且无法撤销。';

  @override
  String get errVaultLocked => '请先解锁应用';

  @override
  String get errDuplicateAccount => '已存在相同发行方与账户名称的账户';

  @override
  String get errDuplicateSecret => '该密钥已被其他账户使用';

  @override
  String get errInvalidQr => '该二维码不是有效的 TOTP 账户';

  @override
  String get errInvalidSecret => '密钥不是有效的 Base32 编码';

  @override
  String get errInvalidDigits => '位数必须是 6、7 或 8';

  @override
  String get errInvalidPeriod => '周期必须在 1 到 300 秒之间';

  @override
  String get errInvalidT0 => 'T0 必须在 0 到 4102444800 秒之间';

  @override
  String get errInvalidAlgorithm => '不支持的算法';

  @override
  String get errInvalidLabel => '发行方或账户名称无效';

  @override
  String get errLabelTooLong => '发行方或账户名称过长';

  @override
  String get errCameraDenied => '相机权限被拒绝';

  @override
  String get errCameraUnavailable => '相机不可用';

  @override
  String get errSecureStorage => '当前设备的安全存储不可用';

  @override
  String get errMasterKeyMissing => '加密密钥缺失';

  @override
  String get errMasterKeyMismatch => '加密密钥与数据不匹配';

  @override
  String get errCrypto => '解密失败';

  @override
  String get errBackupCorrupted => '备份文件已损坏';

  @override
  String get errBackupWrongPassword => '密码错误，或文件已损坏';

  @override
  String get errBackupUnsupported => '不支持该备份版本';

  @override
  String get errBackupTooLarge => '备份文件过大';

  @override
  String get errBackupContent => '备份中包含无效的账户数据';

  @override
  String get errBiometricUnavailable => '生物识别不可用';

  @override
  String get errBiometricFailed => '身份验证失败';

  @override
  String get errBiometricLockedOut => '尝试次数过多，请稍后再试';

  @override
  String get errBiometricNotEnrolled => '尚未录入指纹或面容';

  @override
  String get errBiometricCancelled => '已取消身份验证';

  @override
  String get errBiometricUiUnavailable => '当前会话无法使用设备身份验证';

  @override
  String get errTimeSync => '无法连接时间服务器';

  @override
  String get errAccountMissing => '该账户已不存在';

  @override
  String get errOtpUnavailable => '当前时间无法生成验证码';

  @override
  String get errDatabase => '本地存储失败';

  @override
  String get errInvalidAccountData => '账户数据无效';

  @override
  String get errDraftMissing => '待保存的密钥已过期，请重新开始';

  @override
  String get errBackupCancelled => '已取消';

  @override
  String get homeEmptyTitle => '还没有账户';

  @override
  String get homeEmptyBody => '扫描二维码或输入设置密钥，添加你的第一个验证器账户。';

  @override
  String get homeScanButton => '扫描二维码';

  @override
  String get homeRestoreFromBackup => '从备份恢复';

  @override
  String get homeManualButton => '输入设置密钥';

  @override
  String get homeNoResults => '没有匹配的账户';

  @override
  String get homeSortCustom => '自定义顺序';

  @override
  String get homeSortAlphabetical => '按名称排序';

  @override
  String get homeSortTitle => '账户排序';

  @override
  String get homeReorderTitle => '调整账户顺序';

  @override
  String get homeReorderHint => '拖动右侧手柄调整顺序。';

  @override
  String get homeClockSuspect => '设备时间被修改 · 已使用保护时间';

  @override
  String get homeSyncSynced => '时间已同步';

  @override
  String get homeSyncCached => '使用缓存时间';

  @override
  String get homeSyncFailed => '离线 · 使用设备时间';

  @override
  String get homeSyncNever => '时间未同步';

  @override
  String get lockTitle => 'Tessera 已锁定';

  @override
  String get lockSubtitle => '解锁后查看验证码。';

  @override
  String get lockUnlock => '解锁';

  @override
  String get lockUseDeviceCredential => '使用设备 PIN';

  @override
  String get lockBiometricFallbackNotice => '生物识别不可用，已恢复设备 PIN 解锁。';

  @override
  String get lockAuthenticating => '正在验证…';

  @override
  String get lockFailed => '身份验证未通过';

  @override
  String get lockPrivacyNote => '密钥始终保留在本机';

  @override
  String get setupTitle => '保护你的验证码';

  @override
  String get setupBody => 'Tessera 将全部账户加密保存在本机。启用应用锁后，其他人无法打开应用查看验证码。';

  @override
  String get setupEnable => '启用应用锁';

  @override
  String get setupFeatureLocal => '完全离线、仅存本机';

  @override
  String get setupFeatureBiometric => '指纹或面容解锁';

  @override
  String get setupFeatureBackup => '使用自设密码的加密备份';

  @override
  String get setupNoAuthTitle => '未设置设备身份验证';

  @override
  String get setupNoAuthBody => '请先在设备设置中录入指纹、面容或设置屏幕锁，然后返回此处启用应用锁。';

  @override
  String get detailsTitle => '账户详情';

  @override
  String get detailsCopyCode => '复制验证码';

  @override
  String get detailsDeleteTitle => '删除此账户？';

  @override
  String get detailsDeleteBody => '该账户及其密钥将从本机永久移除。';

  @override
  String get editTitle => '编辑账户';

  @override
  String get editSecretOptional => '新的设置密钥（可选）';

  @override
  String get editSecretHelper => '留空则保留当前密钥。';

  @override
  String get editShowSecret => '显示密钥';

  @override
  String get editHideSecret => '隐藏密钥';

  @override
  String get editReplaceWarning => '替换密钥后，该账户的旧密钥将立即失效。';

  @override
  String get editReplaceConfirmTitle => '替换此账户的密钥？';

  @override
  String editReplaceConfirmBody(String account) {
    return '这会立即替换 $account 的设置密钥。';
  }

  @override
  String get editReplaceConfirmCodeLabel => '使用新密钥生成的验证码';

  @override
  String get editReplaceConfirmWarning => '旧密钥会立刻失效。如果取消，不会做任何更改。';

  @override
  String get editReplaceConfirmAction => '替换密钥';

  @override
  String get addTitle => '添加账户';

  @override
  String get addManualTitle => '输入设置密钥';

  @override
  String get addManualSubtitle => '手动输入 Base32 设置密钥';

  @override
  String get addPasteLinkTitle => '粘贴设置链接';

  @override
  String get addPasteLinkSubtitle => '导入从服务复制的 otpauth:// 链接';

  @override
  String get addPasteLinkHint => 'otpauth://totp/...';

  @override
  String get addPasteLinkHelper => '链接只在本机解析，不会发送到任何地方。它包含你的设置密钥。';

  @override
  String get addPasteLinkEmpty => '请先粘贴设置链接';

  @override
  String get addT0Helper => 'Unix 纪元起点（秒），0 为标准值。';

  @override
  String get addScanTitle => '扫描二维码';

  @override
  String get addScanHint => '将相机对准服务方提供的二维码。';

  @override
  String get addScanAgain => '重新扫描';

  @override
  String get addTorchOn => '打开手电筒';

  @override
  String get addTorchOff => '关闭手电筒';

  @override
  String get addGallery => '从相册选择';

  @override
  String get addPreviewTitle => '确认账户';

  @override
  String get addSaveAccount => '添加账户';

  @override
  String get addIssuerHint => '例如 Microsoft';

  @override
  String get addAccountHint => '例如 alice@example.com';

  @override
  String get addSecretHint => 'Base32 设置密钥';

  @override
  String get addSecretHelper => '空格和连字符会被忽略，密钥将被加密保存。';

  @override
  String get addAdvanced => '高级选项';

  @override
  String get addPreviewCode => '实时预览';

  @override
  String get addPreviewUnavailable => '当前时间无法预览';

  @override
  String get addIssuerConflict => '二维码标签中的发行方与 issuer 参数不一致，已采用参数值。';

  @override
  String get addInvalidIssuer => '发行方过长或包含控制字符';

  @override
  String get addInvalidAccount => '账户名称过长或包含控制字符';

  @override
  String get addCameraPermissionTitle => '需要相机权限';

  @override
  String get addCameraPermissionBody => 'Tessera 仅在扫描二维码时使用相机。你可以在设备设置中允许该权限。';

  @override
  String get addDuplicateTitle => '账户已存在';

  @override
  String get addDuplicateBody => '已存在相同发行方与名称的账户，请直接编辑现有账户。';

  @override
  String get addScanFromGalleryFailed => '该图片中未找到二维码';

  @override
  String get settingsTitle => '设置';

  @override
  String get settingsSecurity => '安全';

  @override
  String get settingsAppLock => '应用锁';

  @override
  String get settingsAppLockSubtitle => '打开 Tessera 时需要身份验证';

  @override
  String get settingsBiometricOnly => '仅使用生物识别';

  @override
  String get settingsBiometricOnlySubtitle => '不允许使用设备 PIN 作为回退';

  @override
  String get settingsBiometricOnlyUnavailable => '请先在设备设置中录入指纹或面容';

  @override
  String get settingsBiometricOnlyWarning => '生物识别不可用时会自动恢复设备 PIN 解锁，避免将你锁在应用外';

  @override
  String get settingsAutoLock => '离开应用后锁定';

  @override
  String get settingsAutoLockImmediate => '立即';

  @override
  String get settingsAutoLock30s => '30 秒后';

  @override
  String get settingsAutoLock1m => '1 分钟后';

  @override
  String get settingsAutoLock5m => '5 分钟后';

  @override
  String get settingsAutoLockNever => '从不';

  @override
  String get settingsScreenProtection => '禁止截屏';

  @override
  String get settingsScreenProtectionSubtitle => '阻止截图和任务切换预览';

  @override
  String get settingsScreenProtectionUnavailable => '当前设备不支持';

  @override
  String get settingsScreenProtectionIos => '屏幕保护';

  @override
  String get settingsScreenProtectionSubtitleIos =>
      '在任务切换和录屏时隐藏验证码；iOS 不允许应用阻止系统截图。';

  @override
  String get settingsClipboardClear => '自动清空剪贴板';

  @override
  String get settingsClipboardClearSubtitle => '复制验证码 30 秒后清空';

  @override
  String get settingsAppearance => '外观';

  @override
  String get settingsTheme => '主题';

  @override
  String get settingsThemeSystem => '跟随系统';

  @override
  String get settingsThemeLight => '浅色';

  @override
  String get settingsThemeDark => '深色';

  @override
  String get settingsLanguage => '语言';

  @override
  String get settingsLanguageSystem => '跟随系统';

  @override
  String get settingsLanguageEnglish => 'English';

  @override
  String get settingsLanguageChinese => '中文';

  @override
  String get settingsData => '数据';

  @override
  String get settingsBackup => '创建加密备份';

  @override
  String get settingsBackupSubtitle => '使用密码保护全部账户';

  @override
  String get settingsRestore => '恢复备份';

  @override
  String get settingsRestoreSubtitle => '从 Tessera 备份导入账户';

  @override
  String get settingsTime => '时间';

  @override
  String get settingsTimeSync => '时间同步';

  @override
  String settingsTimeOffset(int milliseconds) {
    return '偏差：$milliseconds 毫秒';
  }

  @override
  String settingsTimeLastSync(String time) {
    return '上次同步：$time';
  }

  @override
  String settingsTimeServer(String server) {
    return '服务器：$server';
  }

  @override
  String get settingsTimeNever => '从未同步';

  @override
  String get settingsTimeSynced => '已同步';

  @override
  String get settingsTimeCached => '使用缓存偏差';

  @override
  String get settingsTimeFailed => '上次同步失败';

  @override
  String get settingsClockSuspect => '检测到设备时间被修改，Tessera 正在使用单调时钟。';

  @override
  String get settingsSyncing => '正在同步…';

  @override
  String get settingsAbout => '关于';

  @override
  String get settingsPrivacy => '隐私';

  @override
  String get settingsPrivacyBody =>
      'Tessera 没有账号、没有服务器、没有统计分析，生成验证码不联网。所有数据都保留在本机。';

  @override
  String get settingsLicenses => '开源许可';

  @override
  String get settingsClearData => '清除全部数据';

  @override
  String get settingsClearDataSubtitle => '删除账户和加密密钥';

  @override
  String get settingsClearDataTitle => '清除全部数据？';

  @override
  String get settingsClearDataBody => '本机上的所有账户、密钥和主密钥都将被删除，且无法恢复。请确认你已有备份。';

  @override
  String get settingsClearDataConfirm => '永久清除';

  @override
  String get settingsDangerZone => '危险区域';

  @override
  String get settingsCleared => '本机数据已全部清除';

  @override
  String get settingsBiometricEnableTitle => '请验证身份';

  @override
  String get settingsBiometricEnableBody => '更改应用锁设置前，请先确认你的身份。';

  @override
  String get settingsLockDisableTitle => '关闭应用锁？';

  @override
  String get settingsLockDisableBody => '任何拿到这台已解锁设备的人都可以打开 Tessera 查看验证码。';

  @override
  String get settingsNoAuthWarning => '请先设置设备身份验证，再启用应用锁。';

  @override
  String get backupTitle => '加密备份';

  @override
  String get backupIntro =>
      '将全部账户打包为一个文件，使用你设置的密码，通过 Argon2id 与 AES-256-GCM 加密。';

  @override
  String get backupPassword => '备份密码';

  @override
  String get backupPasswordConfirm => '确认密码';

  @override
  String get backupPasswordHelper => '至少 8 个字符。Tessera 无法找回该密码。';

  @override
  String get backupNoAccounts => '请先添加账户再创建备份';

  @override
  String get backupCreate => '创建备份';

  @override
  String get backupProgress => '正在加密账户…';

  @override
  String get backupReady => '备份已就绪';

  @override
  String get backupSave => '保存备份文件';

  @override
  String get backupSaved => '备份已保存';

  @override
  String get backupCancelled => '已取消保存';

  @override
  String get backupFailed => '备份创建失败';

  @override
  String get backupSecurityNote => '文件中包含加密后的密钥。请妥善保管，并牢记密码。';

  @override
  String get backupStepPassword => '设置密码';

  @override
  String get backupStepReady => '已就绪';

  @override
  String get backupStepSave => '保存';

  @override
  String get backupChangePassword => '更改密码';

  @override
  String get backupShareFailed => '无法打开分享面板';

  @override
  String get backupStrengthWeak => '密码较弱';

  @override
  String get backupStrengthGood => '密码强度一般';

  @override
  String get backupStrengthStrong => '密码强度良好';

  @override
  String get restoreTitle => '恢复备份';

  @override
  String get restoreIntro => '选择 Tessera 备份文件。只有输入密码并确认后才会导入。';

  @override
  String get restorePick => '选择备份文件';

  @override
  String get restorePasswordTitle => '输入备份密码';

  @override
  String get restoreVerify => '验证';

  @override
  String get restorePreviewTitle => '确认恢复';

  @override
  String restoreCreatedAt(String date) {
    return '创建时间：$date';
  }

  @override
  String restoreAccountCount(int count) {
    return '$count 个账户';
  }

  @override
  String restoreDuplicates(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个重复账户',
      zero: '没有重复账户',
    );
    return '$_temp0';
  }

  @override
  String get restoreSkipSubtitle => '保留本机已有账户';

  @override
  String get restoreOverwriteSubtitle => '用备份数据替换匹配的账户';

  @override
  String get restoreOverwriteConfirmTitle => '覆盖已有账户？';

  @override
  String restoreOverwriteConfirmBody(int added, int overwritten) {
    return '这会新增 $added 个账户，并替换 $overwritten 个已有账户。被替换的密钥无法恢复。';
  }

  @override
  String get restoreOverwriteConfirmAction => '覆盖';

  @override
  String get restoreStart => '开始恢复';

  @override
  String get restoreProgress => '正在解密并导入…';

  @override
  String restoreSuccess(int added, int updated, int skipped) {
    return '新增 $added 个 · 覆盖 $updated 个 · 跳过 $skipped 个';
  }

  @override
  String get restoreFailed => '恢复失败，未保存任何更改。';

  @override
  String get restoreFileTooLarge => '该文件过大，不可能是 Tessera 备份';

  @override
  String get restoreCorrupted => '文件已损坏，或不是 Tessera 备份';

  @override
  String get restoreWrongPassword => '密码错误';

  @override
  String get restoreUnsupported => '该备份由更高版本创建';

  @override
  String get restoreInvalid => '备份中包含无效账户';

  @override
  String get restoreNoFile => '未选择文件';

  @override
  String get restoreDone => '恢复完成';

  @override
  String get aboutTitle => '关于 Tessera';

  @override
  String get aboutBody =>
      '独立的离线 TOTP 身份验证器。无需账号、无云端、无遥测。你的密钥由设备密钥库（Keystore / Keychain）中的密钥加密。';

  @override
  String get aboutPrivacy => '隐私';

  @override
  String get aboutPrivacyBody =>
      'Tessera 不会通过网络发送账户数据或密钥。唯一可选的联网行为是时间同步，仅与公共 NTP 服务器交换时间戳。';

  @override
  String get aboutLicenses => '开源许可';

  @override
  String get aboutRfc => 'TOTP 遵循 RFC 6238，HOTP 遵循 RFC 4226。';

  @override
  String get lockNow => '立即锁定';

  @override
  String get settingsTimeSyncSubtitle => '联网时使用 NTP 校时，验证码始终可离线生成';

  @override
  String get restoreStrategy => '如果账户已存在';

  @override
  String get labelCode => '验证码';

  @override
  String get addPreviewDoneEditing => '完成编辑';

  @override
  String get addPreviewDefaultConfig => '标准配置：SHA1 · 6 位 · 30 秒';

  @override
  String get addPreviewDiscardTitle => '放弃更改？';

  @override
  String get addPreviewDiscardBody => '你对这个账户的修改尚未保存。';

  @override
  String get actionKeepEditing => '继续编辑';

  @override
  String get actionDiscard => '放弃更改';

  @override
  String get addPreviewEdit => '修改信息';

  @override
  String get actionLockNow => '立即锁定';

  @override
  String get accountAdded => '账户已添加';

  @override
  String get accountUpdated => '账户已更新';

  @override
  String get moreActions => '更多操作';
}
