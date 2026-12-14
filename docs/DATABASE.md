# 数据库

Tessera 使用 Drift（SQLite）。数据库文件**本身不加密**，但每条账户记录的全部敏感字段
都在应用层用 AES-256-GCM 加密。数据库文件不参与 Android 云备份/设备迁移。

## 1. 表结构（schemaVersion = 1）

### `account_records`

| 列 | 类型 | 说明 |
|---|---|---|
| `id` | TEXT PK | 随机 UUID v4，不含账户信息 |
| `payload` | BLOB | AES-256-GCM 密文（`AccountPayloadCodec`） |
| `nonce` | BLOB | 12 字节随机 GCM nonce |
| `mac` | BLOB | 16 字节 GCM tag |
| `key_version` | INT | 主密钥版本，当前为 1 |
| `identity_hmac` | BLOB UNIQUE | HMAC-SHA256(master, 规范化 issuer + 账户名) |
| `secret_hmac` | BLOB | HMAC-SHA256(master, secret bytes)，检测同密钥 |
| `sort_index` | INT | 自定义排序位置（连续整数） |
| `created_at` | INT | Unix 毫秒 |
| `updated_at` | INT | Unix 毫秒 |

唯一索引只加在 `identity_hmac` 上；`secret_hmac` 允许重复，以便对“同一密钥不同账户”
给出警告而不是直接拒绝。

### `setting_records`

| 列 | 类型 | 说明 |
|---|---|---|
| `key` | TEXT PK | 稳定键名 |
| `value` | TEXT | 字符串值 |

设置项键名：

| 键 | 取值 |
|---|---|
| `settings.lock.enabled` | `true` / `false` |
| `settings.lock.biometric_only` | `true` / `false` |
| `settings.lock.auto_lock` | `immediately` / `30s` / `60s` / `300s` / `never` |
| `settings.security.screen_protection` | `true` / `false` |
| `settings.security.clipboard_clear` | `true` / `false` |
| `settings.ui.theme` | `system` / `light` / `dark` |
| `settings.ui.language` | `system` / `en` / `zh` |
| `settings.ui.sort_order` | `custom` / `alphabetical` |
| `settings.onboarding.security_prompt_done` | `true` / `false` |

## 2. 加密载荷格式

`AccountPayloadCodec` 使用定长大端头 + UTF-8/原始字节：

```
offset  size  field
0       1     formatVersion (=1)
1       1     algorithm (0=SHA1, 1=SHA256, 2=SHA512)
2       1     digits (6..8)
3       1     reserved (=0)
4       2     period seconds (1..300)
6       4     t0 seconds (0..4102444800)
10      2     issuer byte length
12      2     accountName byte length
14      2     secret byte length
16      ...   issuer UTF-8
...     ...   accountName UTF-8
...     ...   secret bytes
```

限制：issuer/账户名各 ≤ 1024 字节，secret ≤ 1024 字节；解码时逐项校验，失败抛
`InvalidAccountDataException('payload_invalid')`，不返回部分结果。

AAD：`tessera/account/v1|<id>|<keyVersion>`。它把密文与具体行、主密钥版本绑定。

## 3. 重复检测

- **规范化身份**：`trim`、转小写、连续空白折叠为一个空格，然后
  `HMAC-SHA256(master, "identity|issuer|accountName")`。
- **密钥**：`HMAC-SHA256(master, "secret|" + secretBytes)`。
- 添加/编辑时先查 `identity_hmac`，再查 `secret_hmac`；仓储层在事务内再次校验，防止
  绕过 UI。
- 由于 HMAC 使用主密钥，数据库被复制到另一设备后无法用于离线字典比对（除非攻击者
  同时拿到主密钥）。

## 4. 迁移策略

- `schemaVersion = 1`，`onCreate` 建表。
- `onUpgrade` 目前为空；未来版本必须：
  1. 只做增量变更，不删除账户行；
  2. 生成 Drift schema 快照并加入迁移测试；
  3. 修改载荷格式时递增载荷 `formatVersion`，保留旧版本读取分支；
  4. 主密钥轮换必须单独设计（当前 `key_version` 只支持 1）。

`beforeOpen` 每次连接执行：

```sql
PRAGMA foreign_keys = ON;
PRAGMA secure_delete = ON;
```

## 5. 事务与排序

- 添加：插入行 + 必要时重排，在同一事务内。
- 删除：删除行后重新压缩 `sort_index`，避免空洞。
- 重排：校验 ID 集合与现有账户完全一致、无重复、数量一致，然后在一个事务内更新所有
  `sort_index`。
- 恢复导入：`importAccounts` 使用单事务；任何一条失败全部回滚，并清零已导入的明文
  Secret。

## 6. 测试中的数据库

`test/helpers/test_harness.dart` 使用 `NativeDatabase.memory()`，每个测试独立。仓储测试
会读取原始行并断言 `payload` 中不包含明文 issuer、账户名或 Secret 字节；同时检查
`identity_hmac` / `secret_hmac` 存在且不可逆。

## 7. 备份与数据库的关系

备份**不导出数据库文件**，而是导出解密后的账户对象，再用独立密码派生的密钥重新加密
（见 `SECURITY.md`）。因此：

- 备份可以跨设备恢复，不依赖原主密钥；
- 备份密码泄露不会直接暴露主密钥；
- 恢复后账户用当前设备的新主密钥重新加密。
