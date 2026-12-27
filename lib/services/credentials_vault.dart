import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

class InvalidPinException implements Exception {
  const InvalidPinException([this.message = 'Incorrect PIN.']);
  final String message;

  @override
  String toString() => message;
}

class VaultLockedException implements Exception {
  const VaultLockedException([this.message = 'Credentials vault is locked.']);
  final String message;

  @override
  String toString() => message;
}

class CredentialsPayload {
  const CredentialsPayload({
    this.platformApiKeys = const {},
  });

  final Map<String, String> platformApiKeys;

  CredentialsPayload copyWith({
    Map<String, String>? platformApiKeys,
  }) {
    return CredentialsPayload(
      platformApiKeys: platformApiKeys ?? this.platformApiKeys,
    );
  }

  Map<String, dynamic> toJson() => {
        'platformApiKeys': platformApiKeys,
      };

  factory CredentialsPayload.fromJson(Map<String, dynamic> json) {
    final pRaw = json['platformApiKeys'] as Map<String, dynamic>? ?? const {};
    return CredentialsPayload(
      platformApiKeys: pRaw.map((k, v) => MapEntry(k, v.toString())),
    );
  }
}

/// PIN-encrypted local credentials vault (`credentials.enc`) using
/// PBKDF2-HMAC-SHA256 (100,000 iterations) + AES-256-GCM.
class CredentialsVault {
  CredentialsVault({this.pbkdf2Iterations = 100000});

  final int pbkdf2Iterations;

  static final _cipher = AesGcm.with256bits();
  static final _random = Random.secure();

  SecretKey? _unlockedKey;
  List<int>? _salt;
  CredentialsPayload _cachedPayload = const CredentialsPayload();

  bool get isUnlocked => _unlockedKey != null;
  CredentialsPayload get cachedPayload => _cachedPayload;

  Future<bool> exists(File vaultFile) => vaultFile.exists();

  /// Creates a new encrypted `credentials.enc` protected by [pin].
  Future<void> create(File vaultFile, String pin) async {
    _validatePin(pin);
    final salt = _randomBytes(16);
    final key = await _deriveKey(pin, salt);
    _salt = salt;
    _unlockedKey = key;
    _cachedPayload = const CredentialsPayload();
    await _writeEncrypted(vaultFile, _cachedPayload);
  }

  /// Unlocks an existing `credentials.enc` with [pin].
  /// Throws [InvalidPinException] if the PIN is wrong or MAC check fails.
  Future<CredentialsPayload> unlock(File vaultFile, String pin) async {
    if (!await vaultFile.exists()) {
      throw const InvalidPinException('Credentials file does not exist.');
    }
    final raw = await vaultFile.readAsString();
    final envelope = jsonDecode(raw) as Map<String, dynamic>;
    final salt = base64Decode(envelope['salt'] as String);
    final nonce = base64Decode(envelope['nonce'] as String);
    final macBytes = base64Decode(envelope['mac'] as String);
    final cipherBytes = base64Decode(envelope['ciphertext'] as String);
    final iterations =
        (envelope['iterations'] as num?)?.toInt() ?? pbkdf2Iterations;

    final key = await _deriveKey(pin, salt, iterations: iterations);
    final secretBox = SecretBox(
      cipherBytes,
      nonce: nonce,
      mac: Mac(macBytes),
    );

    try {
      final clearBytes = await _cipher.decrypt(secretBox, secretKey: key);
      final decoded =
          jsonDecode(utf8.decode(clearBytes)) as Map<String, dynamic>;
      _salt = salt;
      _unlockedKey = key;
      _cachedPayload = CredentialsPayload.fromJson(decoded);
      return _cachedPayload;
    } on SecretBoxAuthenticationError {
      throw const InvalidPinException('Incorrect PIN. Please try again.');
    } catch (_) {
      throw const InvalidPinException('Incorrect PIN or corrupted vault.');
    }
  }

  /// Saves updated credentials using the currently unlocked key and a fresh nonce.
  Future<void> save(File vaultFile, CredentialsPayload payload) async {
    if (_unlockedKey == null || _salt == null) {
      throw const VaultLockedException();
    }
    _cachedPayload = payload;
    await _writeEncrypted(vaultFile, payload);
  }

  /// Re-encrypts `credentials.enc` with a new PIN after verifying [currentPin].
  Future<void> changePin(
    File vaultFile, {
    required String currentPin,
    required String newPin,
  }) async {
    _validatePin(newPin);
    final payload = await unlock(vaultFile, currentPin);
    final newSalt = _randomBytes(16);
    final newKey = await _deriveKey(newPin, newSalt);
    _salt = newSalt;
    _unlockedKey = newKey;
    _cachedPayload = payload;
    await _writeEncrypted(vaultFile, payload);
  }

  void lock() {
    _unlockedKey = null;
    _salt = null;
    _cachedPayload = const CredentialsPayload();
  }

  Future<void> _writeEncrypted(
    File vaultFile,
    CredentialsPayload payload,
  ) async {
    final key = _unlockedKey!;
    final salt = _salt!;
    final nonce = _randomBytes(12);
    final plaintext = utf8.encode(jsonEncode(payload.toJson()));

    final box = await _cipher.encrypt(
      plaintext,
      secretKey: key,
      nonce: nonce,
    );

    final envelope = {
      'version': 1,
      'kdf': 'PBKDF2-HMAC-SHA256',
      'iterations': pbkdf2Iterations,
      'cipher': 'AES-256-GCM',
      'salt': base64Encode(salt),
      'nonce': base64Encode(box.nonce),
      'mac': base64Encode(box.mac.bytes),
      'ciphertext': base64Encode(box.cipherText),
    };

    await vaultFile.parent.create(recursive: true);
    final tmp = File('${vaultFile.path}.tmp');
    await tmp.writeAsString(
      const JsonEncoder.withIndent('  ').convert(envelope),
    );
    await tmp.rename(vaultFile.path);
  }

  Future<SecretKey> _deriveKey(
    String pin,
    List<int> salt, {
    int? iterations,
  }) {
    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations ?? pbkdf2Iterations,
      bits: 256,
    );
    return pbkdf2.deriveKeyFromPassword(password: pin, nonce: salt);
  }

  void _validatePin(String pin) {
    if (pin.trim().length < 4) {
      throw const InvalidPinException('PIN must be at least 4 characters.');
    }
  }

  List<int> _randomBytes(int length) {
    return List<int>.generate(length, (_) => _random.nextInt(256));
  }
}
