import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart';

import '../../core/crypto/secret_bytes.dart';
import '../../core/error/app_exception.dart';
import '../../domain/entities/backup_account.dart';
import '../../domain/entities/otp_config.dart';

/// Argon2id parameters stored in a backup file.
///
/// The parameter object is a plain value and does not retain secrets. The
/// production defaults follow the OWASP recommendation (19 MiB, 2 iterations,
/// single lane). [fromJson] enforces the accepted bounds strictly so a hostile
/// file cannot request an unreasonable amount of work or a non-AES-256 key.
final class BackupKdfParams {
  /// Creates a parameter set.
  ///
  /// The constructor accepts any values so tests and development builds can
  /// use cheap parameters. Files are always read through [fromJson], which
  /// applies the strict production bounds unless a lower memory floor is
  /// explicitly requested by a caller that owns both encode and decode.
  const BackupKdfParams({
    this.memoryKiB = defaultMemoryKiB,
    this.iterations = defaultIterations,
    this.parallelism = defaultParallelism,
    this.keyLength = requiredKeyLength,
  });

  /// Production memory cost in 1 KiB blocks (19 MiB).
  static const int defaultMemoryKiB = 19456;

  /// Production iteration count.
  static const int defaultIterations = 2;

  /// Production parallelism (single lane).
  static const int defaultParallelism = 1;

  /// AES-256 requires a 32-byte key.
  static const int requiredKeyLength = 32;

  /// Smallest memory cost accepted from a backup file.
  static const int minMemoryKiB = 8192;

  /// Largest memory cost accepted from a backup file.
  static const int maxMemoryKiB = 262144;

  /// Smallest iteration count accepted from a backup file.
  static const int minIterations = 1;

  /// Largest iteration count accepted from a backup file.
  static const int maxIterations = 10;

  /// Smallest parallelism accepted from a backup file.
  static const int minParallelism = 1;

  /// Largest parallelism accepted from a backup file.
  static const int maxParallelism = 4;

  /// Memory cost in 1 KiB blocks.
  final int memoryKiB;

  /// Number of Argon2id passes.
  final int iterations;

  /// Number of Argon2id lanes.
  final int parallelism;

  /// Derived key length in bytes.
  final int keyLength;

  /// Whether every field fits the production backup-file bounds.
  bool get isValid =>
      memoryKiB >= minMemoryKiB &&
      memoryKiB <= maxMemoryKiB &&
      iterations >= minIterations &&
      iterations <= maxIterations &&
      parallelism >= minParallelism &&
      parallelism <= maxParallelism &&
      keyLength == requiredKeyLength;

  /// Serializes the numeric parameters.
  ///
  /// The file-level `type` and `salt` fields are owned by [BackupCodec].
  Map<String, Object?> toJson() => <String, Object?>{
    'memoryKiB': memoryKiB,
    'iterations': iterations,
    'parallelism': parallelism,
    'keyLength': keyLength,
  };

  /// Parses and strictly validates backup-file parameters.
  ///
  /// Throws [BackupException] with [BackupError.invalidContent] when a value is
  /// missing, of the wrong type, or outside the accepted bounds.
  ///
  /// [minimumMemoryKiB] exists for callers that deliberately configure a
  /// cheaper codec (for example tests) and must allow the matching file. The
  /// default is the production floor.
  factory BackupKdfParams.fromJson(
    Map<String, Object?> json, {
    int minimumMemoryKiB = minMemoryKiB,
  }) {
    final memoryKiB = _readInt(json, 'memoryKiB', BackupError.invalidContent);
    final iterations = _readInt(json, 'iterations', BackupError.invalidContent);
    final parallelism = _readInt(
      json,
      'parallelism',
      BackupError.invalidContent,
    );
    final keyLength = _readInt(json, 'keyLength', BackupError.invalidContent);
    if (memoryKiB < minimumMemoryKiB ||
        memoryKiB > maxMemoryKiB ||
        iterations < minIterations ||
        iterations > maxIterations ||
        parallelism < minParallelism ||
        parallelism > maxParallelism ||
        keyLength != requiredKeyLength) {
      throw const BackupException(BackupError.invalidContent);
    }
    return BackupKdfParams(
      memoryKiB: memoryKiB,
      iterations: iterations,
      parallelism: parallelism,
      keyLength: keyLength,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BackupKdfParams &&
          memoryKiB == other.memoryKiB &&
          iterations == other.iterations &&
          parallelism == other.parallelism &&
          keyLength == other.keyLength;

  @override
  int get hashCode =>
      Object.hash(memoryKiB, iterations, parallelism, keyLength);

  @override
  String toString() =>
      'BackupKdfParams(memoryKiB: $memoryKiB, iterations: $iterations, '
      'parallelism: $parallelism, keyLength: $keyLength)';
}

/// Decrypted backup material plus file metadata.
///
/// The caller owns [accounts] and must call [BackupAccountSecret.dispose] for
/// every entry once the material is imported or discarded. Instances are plain
/// value objects so they can cross an isolate boundary.
final class DecodedBackupData {
  /// Creates a result.
  const DecodedBackupData({required this.createdAt, required this.accounts});

  /// Creation timestamp recorded by the exporting device, normalized to UTC.
  final DateTime? createdAt;

  /// Decrypted accounts in file order.
  final List<BackupAccountSecret> accounts;
}

/// Password-protected backup file codec (format version 1).
///
/// The wire format is a compact UTF-8 JSON envelope whose only secret-bearing
/// field is `ciphertext`:
///
/// ```json
/// {
///   "magic": "TESSERA-BACKUP",
///   "formatVersion": 1,
///   "createdAt": "2026-01-01T00:00:00.000Z",
///   "appVersion": "1.0.0",
///   "kdf": {
///     "type": "argon2id",
///     "salt": "<base64>",
///     "memoryKiB": 19456,
///     "iterations": 2,
///     "parallelism": 1,
///     "keyLength": 32
///   },
///   "cipher": {"type": "AES-256-GCM", "nonce": "<base64>"},
///   "ciphertext": "<base64>",
///   "tag": "<base64>",
///   "checksum": "<hex sha256(ciphertext || tag)>"
/// }
/// ```
///
/// The plaintext is a compact binary payload (`TBA1` magic, big-endian
/// integers, UTF-8 labels, and raw secret bytes). Secrets therefore never
/// become immutable Dart strings. AES-GCM authenticates an AAD string that
/// pins the format version, every KDF parameter, the salt, the nonce, and the
/// creation timestamp.
///
/// This class is pure Dart and does not depend on Flutter. It zeroizes every
/// intermediate plaintext or key buffer it allocates, but never mutates
/// caller-owned [BackupAccountSecret] instances.
final class BackupCodec {
  /// Creates a codec.
  ///
  /// [params] is used for [encode]; [decode] always derives the key from the
  /// parameters stored in the file, subject to the configured memory floor.
  /// [random] exists for deterministic tests; production callers should omit
  /// it so salts and nonces come from [Random.secure].
  BackupCodec({
    BackupKdfParams params = const BackupKdfParams(),
    Random? random,
  })
    // ignore: prefer_initializing_formals
    : _params = params,
       _random = random ?? Random.secure();

  /// File magic string stored in the JSON envelope.
  static const String fileMagic = 'TESSERA-BACKUP';

  /// Supported envelope version.
  static const int formatVersion = 1;

  /// KDF identifier stored in the envelope.
  static const String kdfName = 'argon2id';

  /// Cipher identifier stored in the envelope.
  static const String cipherName = 'AES-256-GCM';

  /// Hard upper bound for a backup file (16 MiB).
  static const int maxFileBytes = 16 * 1024 * 1024;

  /// Largest number of accounts allowed in one payload.
  static const int maxAccounts = 4096;

  /// Largest UTF-8 length of an issuer or account name.
  static const int maxLabelBytes = 1024;

  /// Smallest secret length in bytes.
  static const int minSecretBytes = 1;

  /// Largest secret length in bytes.
  static const int maxSecretBytes = 1024;

  /// Salt length in bytes.
  static const int saltLength = 16;

  /// AES-GCM nonce length in bytes.
  static const int nonceLength = 12;

  /// AES-GCM authentication tag length in bytes.
  static const int tagLength = 16;

  /// Smallest accepted password length in UTF-8 bytes.
  static const int minPasswordBytes = 8;

  /// Largest accepted password length in UTF-8 bytes.
  static const int maxPasswordBytes = 1024;

  /// Binary payload magic.
  static const List<int> payloadMagic = <int>[0x54, 0x42, 0x41, 0x31];

  final BackupKdfParams _params;
  final Random _random;

  /// KDF parameters used by [encode].
  BackupKdfParams get params => _params;

  /// Validates the password policy without retaining the password.
  ///
  /// The accepted range is 8..1024 UTF-8 bytes. Throws [ArgumentError] and
  /// never includes the password (or its length in bytes) in the message.
  static void validatePassword(String password) {
    _zeroize(_validatedPasswordBytes(password));
  }

  /// Encrypts [accounts] into a version 1 backup envelope.
  ///
  /// An empty [accounts] list produces a valid, empty backup; callers that
  /// require at least one account must enforce that policy themselves.
  ///
  /// Throws [ArgumentError] for an invalid password, account metadata outside
  /// the supported ranges, or unsupported codec parameters. Throws
  /// [BackupException] with [BackupError.tooLarge] if the envelope would
  /// exceed [maxFileBytes]. Caller-owned secrets are never modified.
  Future<Uint8List> encode({
    required List<BackupAccountSecret> accounts,
    required String password,
    required String appVersion,
    DateTime? now,
  }) async {
    _validateEncodingParams();
    if (accounts.length > maxAccounts) {
      throw const BackupException(BackupError.invalidContent);
    }
    final passwordBytes = _validatedPasswordBytes(password);
    final createdAt = (now ?? DateTime.now()).toUtc();
    final createdAtIso = createdAt.toIso8601String();
    final salt = _nextBytes(saltLength);
    final nonce = _nextBytes(nonceLength);
    final saltBase64 = base64Encode(salt);
    final nonceBase64 = base64Encode(nonce);
    final aad = utf8.encode(
      _buildAad(
        saltBase64: saltBase64,
        memoryKiB: _params.memoryKiB,
        iterations: _params.iterations,
        parallelism: _params.parallelism,
        keyLength: _params.keyLength,
        nonceBase64: nonceBase64,
        createdAtIso: createdAtIso,
      ),
    );
    Uint8List? payload;
    Uint8List? keyBytes;
    try {
      payload = _encodePayload(accounts);
      keyBytes = await _deriveKey(
        passwordBytes: passwordBytes,
        salt: salt,
        params: _params,
      );
      final aesKey = SecretKeyData(keyBytes, overwriteWhenDestroyed: true);
      final List<int> cipherText;
      final List<int> tag;
      try {
        final box = await AesGcm.with256bits().encrypt(
          payload,
          secretKey: aesKey,
          nonce: nonce,
          aad: aad,
        );
        cipherText = List<int>.of(box.cipherText);
        tag = List<int>.of(box.mac.bytes);
      } finally {
        aesKey.destroy();
      }
      final envelope = <String, Object?>{
        'magic': fileMagic,
        'formatVersion': formatVersion,
        'createdAt': createdAtIso,
        'appVersion': appVersion,
        'kdf': <String, Object?>{
          'type': kdfName,
          'salt': saltBase64,
          ..._params.toJson(),
        },
        'cipher': <String, Object?>{'type': cipherName, 'nonce': nonceBase64},
        'ciphertext': base64Encode(cipherText),
        'tag': base64Encode(tag),
        'checksum': _checksumHex(cipherText, tag),
      };
      final fileBytes = Uint8List.fromList(utf8.encode(jsonEncode(envelope)));
      if (fileBytes.length > maxFileBytes) {
        throw const BackupException(BackupError.tooLarge);
      }
      return fileBytes;
    } finally {
      _zeroize(passwordBytes);
      if (payload != null) {
        _zeroize(payload);
      }
      if (keyBytes != null) {
        _zeroize(keyBytes);
      }
    }
  }

  /// Decrypts [fileBytes] and returns the accounts.
  ///
  /// The caller owns the returned list and must dispose every entry.
  /// Throws [BackupException] with a precise [BackupError] and
  /// [ArgumentError] for a password outside the policy.
  Future<List<BackupAccountSecret>> decode({
    required List<int> fileBytes,
    required String password,
  }) async {
    final result = await decodeDetailed(
      fileBytes: fileBytes,
      password: password,
    );
    return result.accounts;
  }

  /// Decrypts [fileBytes] and returns the accounts plus file metadata.
  ///
  /// The caller owns [DecodedBackupData.accounts] and must dispose every
  /// entry. Errors match [decode].
  Future<DecodedBackupData> decodeDetailed({
    required List<int> fileBytes,
    required String password,
  }) async {
    if (fileBytes.length > maxFileBytes) {
      throw const BackupException(BackupError.tooLarge);
    }
    if (fileBytes.isEmpty) {
      throw const BackupException(BackupError.corrupted);
    }
    final passwordBytes = _validatedPasswordBytes(password);
    Uint8List? keyBytes;
    Uint8List? plaintext;
    try {
      final String text;
      try {
        text = utf8.decode(fileBytes);
      } on FormatException {
        throw const BackupException(BackupError.corrupted);
      }
      final Object? decodedJson;
      try {
        decodedJson = jsonDecode(text);
      } on FormatException {
        throw const BackupException(BackupError.corrupted);
      }
      if (decodedJson is! Map<String, Object?>) {
        throw const BackupException(BackupError.corrupted);
      }
      final envelope = decodedJson;
      if (_readString(envelope, 'magic', BackupError.corrupted) != fileMagic) {
        throw const BackupException(BackupError.corrupted);
      }
      if (_readInt(envelope, 'formatVersion', BackupError.corrupted) !=
          formatVersion) {
        throw const BackupException(BackupError.unsupportedVersion);
      }
      final createdAtIso = _readString(
        envelope,
        'createdAt',
        BackupError.corrupted,
      );
      final parsedCreatedAt = createdAtIso.endsWith('Z')
          ? DateTime.tryParse(createdAtIso)
          : null;
      if (parsedCreatedAt == null) {
        throw const BackupException(BackupError.corrupted);
      }
      final createdAt = parsedCreatedAt.toUtc();
      _readString(envelope, 'appVersion', BackupError.corrupted);
      final kdfJson = _readMap(envelope, 'kdf', BackupError.corrupted);
      if (_readString(kdfJson, 'type', BackupError.corrupted) != kdfName) {
        throw const BackupException(BackupError.invalidContent);
      }
      final saltBase64 = _readString(kdfJson, 'salt', BackupError.corrupted);
      final kdf = BackupKdfParams.fromJson(
        kdfJson,
        minimumMemoryKiB: _minimumDecodeMemoryKiB,
      );
      final cipherJson = _readMap(envelope, 'cipher', BackupError.corrupted);
      if (_readString(cipherJson, 'type', BackupError.corrupted) !=
          cipherName) {
        throw const BackupException(BackupError.invalidContent);
      }
      final nonceBase64 = _readString(
        cipherJson,
        'nonce',
        BackupError.corrupted,
      );
      final salt = _decodeBase64(saltBase64, expectedLength: saltLength);
      final nonce = _decodeBase64(nonceBase64, expectedLength: nonceLength);
      final cipherText = _decodeBase64(
        _readString(envelope, 'ciphertext', BackupError.corrupted),
      );
      final tag = _decodeBase64(
        _readString(envelope, 'tag', BackupError.corrupted),
        expectedLength: tagLength,
      );
      if (!_checksumMatches(
        _readString(envelope, 'checksum', BackupError.corrupted),
        cipherText,
        tag,
      )) {
        throw const BackupException(BackupError.corrupted);
      }
      final aad = utf8.encode(
        _buildAad(
          saltBase64: saltBase64,
          memoryKiB: kdf.memoryKiB,
          iterations: kdf.iterations,
          parallelism: kdf.parallelism,
          keyLength: kdf.keyLength,
          nonceBase64: nonceBase64,
          createdAtIso: createdAtIso,
        ),
      );
      keyBytes = await _deriveKey(
        passwordBytes: passwordBytes,
        salt: salt,
        params: kdf,
      );
      final aesKey = SecretKeyData(keyBytes, overwriteWhenDestroyed: true);
      final List<int> clearText;
      try {
        clearText = await AesGcm.with256bits().decrypt(
          SecretBox(cipherText, nonce: nonce, mac: Mac(tag)),
          secretKey: aesKey,
          aad: aad,
        );
      } catch (_) {
        throw const BackupException(BackupError.wrongPassword);
      } finally {
        aesKey.destroy();
      }
      plaintext = Uint8List.fromList(clearText);
      _zeroize(clearText);
      return DecodedBackupData(
        createdAt: createdAt,
        accounts: _decodePayload(plaintext),
      );
    } finally {
      _zeroize(passwordBytes);
      if (plaintext != null) {
        _zeroize(plaintext);
      }
      if (keyBytes != null) {
        _zeroize(keyBytes);
      }
    }
  }

  /// Memory floor applied when a file is parsed.
  ///
  /// A production codec accepts only the production floor. A codec configured
  /// with cheaper parameters (tests, development) additionally accepts files
  /// at that configured floor, never anything below it.
  int get _minimumDecodeMemoryKiB {
    final floor = min(_params.memoryKiB, BackupKdfParams.minMemoryKiB);
    return max(floor, 1);
  }

  void _validateEncodingParams() {
    if (_params.keyLength != BackupKdfParams.requiredKeyLength ||
        _params.iterations < BackupKdfParams.minIterations ||
        _params.iterations > BackupKdfParams.maxIterations ||
        _params.parallelism < BackupKdfParams.minParallelism ||
        _params.parallelism > BackupKdfParams.maxParallelism ||
        _params.memoryKiB < 8 * _params.parallelism ||
        _params.memoryKiB > BackupKdfParams.maxMemoryKiB) {
      throw ArgumentError('unsupported KDF parameters');
    }
  }

  Uint8List _encodePayload(List<BackupAccountSecret> accounts) {
    // Validate every account before a single secret byte is copied, so a
    // rejected export never leaves a partially built buffer behind.
    for (final account in accounts) {
      _validateAccountForEncoding(account);
    }
    final builder = BytesBuilder();
    builder.add(payloadMagic);
    builder.add(_uint32Bytes(accounts.length));
    for (final account in accounts) {
      final issuerBytes = utf8.encode(account.issuer);
      final accountBytes = utf8.encode(account.accountName);
      final secretBytes = account.secret.view;
      final header = Uint8List(19);
      final data = ByteData.sublistView(header);
      data.setUint32(0, account.sortIndex);
      data.setUint8(4, _algorithmCode(account.config.algorithm));
      data.setUint8(5, account.config.digits);
      data.setUint8(6, 0);
      data.setUint16(7, account.config.period);
      data.setUint32(9, account.config.t0Seconds);
      data.setUint16(13, issuerBytes.length);
      data.setUint16(15, accountBytes.length);
      data.setUint16(17, secretBytes.length);
      builder.add(header);
      builder.add(issuerBytes);
      builder.add(accountBytes);
      builder.add(secretBytes);
    }
    final payload = builder.toBytes();
    if (payload.length > maxFileBytes) {
      _zeroize(payload);
      throw const BackupException(BackupError.tooLarge);
    }
    return payload;
  }

  void _validateAccountForEncoding(BackupAccountSecret account) {
    if (!account.config.isValid) {
      throw ArgumentError('account configuration is not valid');
    }
    final issuerLength = utf8.encode(account.issuer).length;
    final accountLength = utf8.encode(account.accountName).length;
    final secretLength = account.secret.view.length;
    if (issuerLength > maxLabelBytes || accountLength > maxLabelBytes) {
      throw ArgumentError('issuer or account name is too long');
    }
    if (secretLength < minSecretBytes || secretLength > maxSecretBytes) {
      throw ArgumentError('secret length is outside 1..1024 bytes');
    }
    if (account.sortIndex < 0 || account.sortIndex > 0xFFFFFFFF) {
      throw ArgumentError('sortIndex is outside the uint32 range');
    }
  }

  List<BackupAccountSecret> _decodePayload(Uint8List payload) {
    final reader = _PayloadReader(payload);
    final magic = reader.readBytes(payloadMagic.length);
    for (var index = 0; index < payloadMagic.length; index++) {
      if (magic[index] != payloadMagic[index]) {
        throw const BackupException(BackupError.corrupted);
      }
    }
    final count = reader.readUint32();
    if (count > maxAccounts) {
      throw const BackupException(BackupError.corrupted);
    }
    final accounts = <BackupAccountSecret>[];
    try {
      for (var index = 0; index < count; index++) {
        final sortIndex = reader.readUint32();
        final algorithmCode = reader.readUint8();
        final digits = reader.readUint8();
        final reserved = reader.readUint8();
        final period = reader.readUint16();
        final t0Seconds = reader.readUint32();
        final issuerLength = reader.readUint16();
        final accountLength = reader.readUint16();
        final secretLength = reader.readUint16();
        if (reserved != 0 ||
            algorithmCode > 2 ||
            digits < OtpConfig.minDigits ||
            digits > OtpConfig.maxDigits ||
            period < OtpConfig.minPeriod ||
            period > OtpConfig.maxPeriod ||
            t0Seconds > OtpConfig.maxT0Seconds ||
            issuerLength > maxLabelBytes ||
            accountLength > maxLabelBytes ||
            secretLength < minSecretBytes ||
            secretLength > maxSecretBytes) {
          throw const BackupException(BackupError.corrupted);
        }
        final issuerBytes = reader.readBytes(issuerLength);
        final accountBytes = reader.readBytes(accountLength);
        final secretBytes = reader.readBytes(secretLength);
        final String issuer;
        final String accountName;
        try {
          issuer = utf8.decode(issuerBytes);
          accountName = utf8.decode(accountBytes);
        } on FormatException {
          throw const BackupException(BackupError.corrupted);
        }
        accounts.add(
          BackupAccountSecret(
            issuer: issuer,
            accountName: accountName,
            config: OtpConfig(
              algorithm: _algorithmFromCode(algorithmCode),
              digits: digits,
              period: period,
              t0Seconds: t0Seconds,
            ),
            secret: SecretBytes(secretBytes),
            sortIndex: sortIndex,
          ),
        );
      }
      if (reader.remaining != 0) {
        throw const BackupException(BackupError.corrupted);
      }
      return accounts;
    } catch (_) {
      for (final account in accounts) {
        account.dispose();
      }
      rethrow;
    }
  }

  Uint8List _nextBytes(int length) {
    final bytes = Uint8List(length);
    for (var index = 0; index < length; index++) {
      bytes[index] = _random.nextInt(256);
    }
    return bytes;
  }
}

/// Encodes a backup inside a background isolate.
///
/// [request] is a sendable map with these keys:
///
/// * `password` ([String])
/// * `appVersion` ([String])
/// * `params` ([Map] of [BackupKdfParams] numeric fields)
/// * `accounts` ([List] of maps with `issuer`, `accountName`, `algorithm`,
///   `digits`, `period`, `t0`, `sortIndex`, and `secret` as [Uint8List])
/// * `nowMicros` (optional [int], microseconds since the Unix epoch, UTC)
///
/// Secret bytes are copied into the isolate, zeroized there, and never
/// converted to a [String]. Throws [ArgumentError] for a malformed request.
Future<Uint8List> encodeBackupInIsolate(Map<String, Object?> request) async {
  final password = request['password'];
  final appVersion = request['appVersion'];
  final paramsJson = request['params'];
  final accountValues = request['accounts'];
  final nowMicros = request['nowMicros'];
  if (password is! String ||
      appVersion is! String ||
      paramsJson is! Map<String, Object?> ||
      accountValues is! List<Object?> ||
      (nowMicros != null && nowMicros is! int)) {
    throw ArgumentError('malformed backup encode request');
  }
  final params = BackupKdfParams.fromJson(paramsJson, minimumMemoryKiB: 1);
  final codec = BackupCodec(params: params);
  final accounts = <BackupAccountSecret>[];
  final rawSecrets = <Uint8List>[];
  try {
    for (final Object? value in accountValues) {
      if (value is! Map<String, Object?>) {
        throw ArgumentError('malformed backup account');
      }
      accounts.add(_accountFromTransfer(value, rawSecrets));
    }
    return await codec.encode(
      accounts: accounts,
      password: password,
      appVersion: appVersion,
      now: nowMicros is int
          ? DateTime.fromMicrosecondsSinceEpoch(nowMicros, isUtc: true)
          : null,
    );
  } finally {
    for (final account in accounts) {
      account.dispose();
    }
    for (final secret in rawSecrets) {
      _zeroize(secret);
    }
  }
}

/// Decodes a backup inside a background isolate.
///
/// [request] is a sendable map with `fileBytes` ([Uint8List]), `password`
/// ([String]), and `params` (the codec's numeric KDF parameters, which set the
/// accepted memory floor). The returned accounts cross the boundary as raw
/// bytes inside [SecretBytes]; the caller owns and must dispose them.
Future<DecodedBackupData> decodeBackupInIsolate(Map<String, Object?> request) {
  final fileBytes = request['fileBytes'];
  final password = request['password'];
  final paramsJson = request['params'];
  if (fileBytes is! Uint8List ||
      password is! String ||
      paramsJson is! Map<String, Object?>) {
    throw ArgumentError('malformed backup decode request');
  }
  final params = BackupKdfParams.fromJson(paramsJson, minimumMemoryKiB: 1);
  final codec = BackupCodec(params: params);
  return codec.decodeDetailed(fileBytes: fileBytes, password: password);
}

BackupAccountSecret _accountFromTransfer(
  Map<String, Object?> value,
  List<Uint8List> rawSecrets,
) {
  final issuer = value['issuer'];
  final accountName = value['accountName'];
  final algorithmCode = value['algorithm'];
  final digits = value['digits'];
  final period = value['period'];
  final t0Seconds = value['t0'];
  final sortIndex = value['sortIndex'];
  final secret = value['secret'];
  if (issuer is! String ||
      accountName is! String ||
      algorithmCode is! int ||
      digits is! int ||
      period is! int ||
      t0Seconds is! int ||
      sortIndex is! int ||
      secret is! Uint8List) {
    throw ArgumentError('malformed backup account');
  }
  if (algorithmCode < 0 || algorithmCode > 2) {
    throw ArgumentError('malformed backup account algorithm');
  }
  rawSecrets.add(secret);
  return BackupAccountSecret(
    issuer: issuer,
    accountName: accountName,
    config: OtpConfig(
      algorithm: _algorithmFromCode(algorithmCode),
      digits: digits,
      period: period,
      t0Seconds: t0Seconds,
    ),
    secret: SecretBytes(secret),
    sortIndex: sortIndex,
  );
}

Future<Uint8List> _deriveKey({
  required Uint8List passwordBytes,
  required Uint8List salt,
  required BackupKdfParams params,
}) async {
  final algorithm = Argon2id(
    memory: params.memoryKiB,
    iterations: params.iterations,
    parallelism: params.parallelism,
    hashLength: params.keyLength,
  );
  final passwordKey = SecretKeyData(
    passwordBytes,
    overwriteWhenDestroyed: true,
  );
  SecretKey? derived;
  try {
    derived = await algorithm.deriveKey(secretKey: passwordKey, nonce: salt);
    final extracted = await derived.extract();
    final bytes = Uint8List.fromList(extracted.bytes);
    extracted.destroy();
    return bytes;
  } finally {
    passwordKey.destroy();
    derived?.destroy();
  }
}

String _buildAad({
  required String saltBase64,
  required int memoryKiB,
  required int iterations,
  required int parallelism,
  required int keyLength,
  required String nonceBase64,
  required String createdAtIso,
}) =>
    'tessera-backup|${BackupCodec.formatVersion}|${BackupCodec.kdfName}|'
    '$saltBase64|$memoryKiB|$iterations|$parallelism|$keyLength|'
    '${BackupCodec.cipherName}|$nonceBase64|$createdAtIso';

int _algorithmCode(OtpAlgorithm algorithm) => switch (algorithm) {
  OtpAlgorithm.sha1 => 0,
  OtpAlgorithm.sha256 => 1,
  OtpAlgorithm.sha512 => 2,
};

OtpAlgorithm _algorithmFromCode(int code) => switch (code) {
  0 => OtpAlgorithm.sha1,
  1 => OtpAlgorithm.sha256,
  2 => OtpAlgorithm.sha512,
  _ => throw const BackupException(BackupError.corrupted),
};

Uint8List _validatedPasswordBytes(String password) {
  final bytes = Uint8List.fromList(utf8.encode(password));
  if (bytes.length < BackupCodec.minPasswordBytes ||
      bytes.length > BackupCodec.maxPasswordBytes) {
    _zeroize(bytes);
    throw ArgumentError(
      'password must be between '
      '${BackupCodec.minPasswordBytes} and '
      '${BackupCodec.maxPasswordBytes} UTF-8 bytes',
    );
  }
  return bytes;
}

Uint8List _uint32Bytes(int value) {
  final bytes = Uint8List(4);
  ByteData.sublistView(bytes).setUint32(0, value);
  return bytes;
}

String _checksumHex(List<int> cipherText, List<int> tag) =>
    sha256.convert(<int>[...cipherText, ...tag]).toString();

bool _checksumMatches(String expected, List<int> cipherText, List<int> tag) {
  if (expected.length != 64) {
    return false;
  }
  final actual = _checksumHex(cipherText, tag);
  var difference = 0;
  for (var index = 0; index < actual.length; index++) {
    difference |=
        _lowerHexCodeUnit(expected.codeUnitAt(index)) ^
        actual.codeUnitAt(index);
  }
  return difference == 0;
}

int _lowerHexCodeUnit(int unit) =>
    unit >= 0x41 && unit <= 0x46 ? unit + 0x20 : unit;

Uint8List _decodeBase64(String value, {int? expectedLength}) {
  final Uint8List bytes;
  try {
    bytes = base64Decode(value);
  } on FormatException {
    throw const BackupException(BackupError.corrupted);
  }
  if (expectedLength != null && bytes.length != expectedLength) {
    throw const BackupException(BackupError.corrupted);
  }
  return bytes;
}

int _readInt(Map<String, Object?> json, String key, BackupError reason) {
  final value = json[key];
  if (value is int) {
    return value;
  }
  throw BackupException(reason);
}

String _readString(Map<String, Object?> json, String key, BackupError reason) {
  final value = json[key];
  if (value is String) {
    return value;
  }
  throw BackupException(reason);
}

Map<String, Object?> _readMap(
  Map<String, Object?> json,
  String key,
  BackupError reason,
) {
  final value = json[key];
  if (value is Map<String, Object?>) {
    return value;
  }
  throw BackupException(reason);
}

void _zeroize(List<int> bytes) {
  bytes.fillRange(0, bytes.length, 0);
}

final class _PayloadReader {
  _PayloadReader(this._bytes);

  final Uint8List _bytes;
  int _offset = 0;

  int get remaining => _bytes.length - _offset;

  int readUint8() {
    _require(1);
    final value = _bytes[_offset];
    _offset += 1;
    return value;
  }

  int readUint16() {
    _require(2);
    final value = ByteData.sublistView(
      _bytes,
      _offset,
      _offset + 2,
    ).getUint16(0);
    _offset += 2;
    return value;
  }

  int readUint32() {
    _require(4);
    final value = ByteData.sublistView(
      _bytes,
      _offset,
      _offset + 4,
    ).getUint32(0);
    _offset += 4;
    return value;
  }

  Uint8List readBytes(int length) {
    _require(length);
    final value = Uint8List.sublistView(_bytes, _offset, _offset + length);
    _offset += length;
    return value;
  }

  void _require(int length) {
    if (length < 0 || remaining < length) {
      throw const BackupException(BackupError.corrupted);
    }
  }
}
