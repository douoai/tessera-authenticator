# 测试

## 1. 运行

```bash
flutter test                 # 全部（unit + widget）
flutter test test/unit       # 纯 Dart / 数据层
flutter test test/widget     # UI
flutter test --coverage
```

本机结果（2026-11-02）：

- `flutter analyze`：**0 issues**
- `flutter test`：**511 passed**（约 16 秒，macOS arm64）
- 无跳过、无 `skip:`、无被删除的测试。

## 2. 测试分层

| 目录 | 内容 |
|---|---|
| `test/unit` | Base32、TOTP/RFC 向量、otpauth、加密、密钥、仓储、时间/SNTP、备份、平台服务、日志、设置 |
| `test/widget` | 主题、环形倒计时、账户卡、首页、添加流程、详情/编辑、设置、关于、备份、恢复 |
| `test/helpers` | `TestHarness`（真实加密 + 内存 Drift + Fake 平台服务）、`InMemorySecureKeyValueStore` |

`TestHarness` 提供：

- 固定时间 `2026-03-01T12:00:15Z`，便于断言确定验证码；
- `seedAccount()` 通过真实 draft → 加密 → 插入流程创建账户；
- Fake 生物识别（可注入失败）、屏幕保护、剪贴板、SNTP；
- `pump()` 自动配置 `AppScope`、三个 Cubit、`MaterialApp` 与本地化；
- `dispose()` 关闭 Cubit、TimeSource、Vault 与数据库。

## 3. RFC 与算法测试

`test/unit/totp_engine_test.dart` 覆盖：

- RFC 4226 附录 D 的 HOTP 计数器 0–9；
- RFC 6238 官方向量：SHA-1 / SHA-256 / SHA-512，T = 59、1111111109、1111111111、
  1234567890、2000000000、20000000000；
- 6/7/8 位、前导零；
- 自定义 period 与 T0、负数/越界时间、零化 secret；
- 与 `otp` 包的差分测试（仅 dev 依赖，生产不使用）。

`test/unit/base32_test.dart`：RFC 4648 编解码、padding、空白/分隔符、非法字符、边界。

`test/unit/otpauth_uri_test.dart`：URL 编码、issuer 冲突、HOTP 拒绝、缺失/非法 secret、
digits/period/t0 边界、超长标签、控制字符。

## 4. 安全相关测试

- `secret_cipher_test`：往返、随机 nonce、AAD 不匹配、错密钥、错版本、截断 tag。
- `key_manager_test`：生成/加载、校验值、损坏、缺失、并发初始化、清零。
- `account_repository_test`：**逐字节断言数据库行不含明文 issuer/账户名/Secret**；
  重复身份、重复密钥、大小写/空白规范化、事务回滚、备份端口、排序校验。
- `backup_codec_test` / `backup_service_test`：错密码、篡改、版本、KDF 参数越界、
  超大文件、事务回滚、备份字节无明文、token 失效。
- `secure_logger_test`：敏感字段与 URI/Base32/hex 脱敏。
- `screen_security_test` / `clipboard_service_test`：平台失败、自动清空。
- Widget：锁定页面不显示验证码、认证失败保持锁定、搜索、删除、设置持久化、备份/恢复
  错误分支、2.0× 字体不溢出、深色主题。

## 5. 测试约定

1. 不删除、不 skip、不弱化断言来换取绿色。
2. Widget 测试不要 `pumpAndSettle`：全局 `TimeSource` Ticker 会持续调度。使用
   `tester.pump(Duration)`。
3. 测试结束卸载组件并 `await harness.dispose()`，确保没有遗留 Timer。
4. 涉及平台的路径使用 Fake；不要伪造真机相机或生物识别成功的结论。
5. 新增安全分支必须同时增加失败用例。

## 6. 已知未覆盖项

- 真实相机二维码扫描（模拟器虚拟摄像头不可靠；仅验证了解码逻辑与权限/错误 UI）。
- 真实指纹/面容（模拟器能力有限；使用 Fake 覆盖状态机）。
- 真机 Keystore 行为、系统剪贴板实现、`FLAG_SECURE` 的实际截屏效果。
- iOS：项目不包含该平台。
- 集成测试需要在在线设备上运行；本机仅有模拟器，结果按模拟器记录。
