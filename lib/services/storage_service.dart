import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/ai_platform.dart';
import '../models/app_settings.dart';
import '../models/chat_models.dart';
import 'credentials_vault.dart';
import 'markdown_export.dart';

/// File-based cross-platform local storage (zero SharedPreferences):
/// - `<dataDir>/credentials.enc`       : PIN-encrypted AES-256-GCM API keys vault
/// - `<dataDir>/platforms.json`        : Platform profiles (API keys stripped)
/// - `<dataDir>/tool_connections.json` : Search tool connections (API keys stripped)
/// - `<dataDir>/settings.json`         : App settings
/// - `<dataDir>/chats/<chat_id>.md`    : One human-readable Markdown file per chat
///   with an embedded lossless `UAC_CHAT_DATA_V1` HTML comment block.
class StorageService {
  StorageService({
    this.baseDirOverride,
    CredentialsVault? vault,
    this.requirePinOverride,
  }) : _vault = vault ?? CredentialsVault();

  static const _chatDataMarkerStart = '<!-- UAC_CHAT_DATA_V1\n';
  static const _chatDataMarkerEnd = '\n-->';

  final Directory? baseDirOverride;
  final CredentialsVault _vault;
  final bool? requirePinOverride;
  Directory? _resolvedRoot;
  CredentialsPayload _mobileCredentials = const CredentialsPayload();

  /// Desktop platforms (Linux, Windows, macOS) protect `credentials.enc` with a
  /// user PIN. Android & iOS rely on OS app-sandbox isolation without a PIN prompt.
  bool get requiresPinProtection =>
      requirePinOverride ??
      (Platform.isLinux || Platform.isWindows || Platform.isMacOS);

  bool get isVaultUnlocked => !requiresPinProtection || _vault.isUnlocked;

  Future<Directory> _rootDir() async {
    if (_resolvedRoot != null) return _resolvedRoot!;
    if (baseDirOverride != null) {
      await baseDirOverride!.create(recursive: true);
      _resolvedRoot = baseDirOverride;
      return _resolvedRoot!;
    }
    final supportDir = await getApplicationSupportDirectory();
    await supportDir.create(recursive: true);
    _resolvedRoot = supportDir;
    return supportDir;
  }

  Future<String> getDataDirectoryPath() async => (await _rootDir()).path;

  Future<File> _credentialsFile() async =>
      File('${(await _rootDir()).path}${Platform.pathSeparator}credentials.enc');

  Future<File> _mobileCredentialsFile() async => File(
        '${(await _rootDir()).path}${Platform.pathSeparator}credentials.json',
      );

  Future<File> _platformsFile() async =>
      File('${(await _rootDir()).path}${Platform.pathSeparator}platforms.json');

  Future<File> _settingsFile() async =>
      File('${(await _rootDir()).path}${Platform.pathSeparator}settings.json');

  Future<Directory> _chatsDir() async {
    final dir = Directory(
      '${(await _rootDir()).path}${Platform.pathSeparator}chats',
    );
    await dir.create(recursive: true);
    return dir;
  }

  Future<File> _chatFile(String chatId) async {
    final safeId = chatId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final dir = await _chatsDir();
    return File('${dir.path}${Platform.pathSeparator}$safeId.md');
  }


  // PIN-Encrypted Credentials Vault
  Future<bool> hasCredentialsVault() async =>
      _vault.exists(await _credentialsFile());

  Future<void> createVaultWithPin(String pin) async =>
      _vault.create(await _credentialsFile(), pin);

  Future<void> unlockVaultWithPin(String pin) async =>
      _vault.unlock(await _credentialsFile(), pin);

  Future<void> changeVaultPin({
    required String currentPin,
    required String newPin,
  }) async =>
      _vault.changePin(
        await _credentialsFile(),
        currentPin: currentPin,
        newPin: newPin,
      );

  void lockVault() => _vault.lock();

  Future<void> loadMobileCredentialsIfNeeded() async {
    if (requiresPinProtection) return;
    final file = await _mobileCredentialsFile();
    if (!await file.exists()) {
      _mobileCredentials = const CredentialsPayload();
      return;
    }
    try {
      final decoded =
          jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      _mobileCredentials = CredentialsPayload.fromJson(decoded);
    } catch (_) {
      _mobileCredentials = const CredentialsPayload();
    }
  }

  Map<String, String> get _activePlatformApiKeys => requiresPinProtection
      ? _vault.cachedPayload.platformApiKeys
      : _mobileCredentials.platformApiKeys;


  // Platforms (metadata in platforms.json, API keys in credentials.enc / credentials.json)
  Future<List<AiPlatform>> loadPlatforms() async {
    final file = await _platformsFile();
    if (!await file.exists()) return [];
    try {
      final list = jsonDecode(await file.readAsString()) as List<dynamic>;
      final keys = _activePlatformApiKeys;
      return list.map((e) {
        final platform = AiPlatform.fromJson(e as Map<String, dynamic>);
        final secret = keys[platform.uid] ?? '';
        return platform.copyWith(apiKey: secret);
      }).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> savePlatforms(List<AiPlatform> platforms) async {
    final file = await _platformsFile();
    // Strip API keys before writing plaintext platforms.json.
    final sanitized = platforms
        .map((p) => p.copyWith(apiKey: '').toJson())
        .toList();
    await _atomicWrite(
      file,
      const JsonEncoder.withIndent('  ').convert(sanitized),
    );

    final platformKeys = <String, String>{
      for (final p in platforms)
        if (p.apiKey.isNotEmpty) p.uid: p.apiKey,
    };

    if (requiresPinProtection) {
      if (_vault.isUnlocked) {
        await _vault.save(
          await _credentialsFile(),
          _vault.cachedPayload.copyWith(platformApiKeys: platformKeys),
        );
      }
    } else {
      _mobileCredentials =
          _mobileCredentials.copyWith(platformApiKeys: platformKeys);
      await _atomicWrite(
        await _mobileCredentialsFile(),
        const JsonEncoder.withIndent('  ').convert(_mobileCredentials.toJson()),
      );
    }
  }

  // Per-Chat Markdown Files (`chats/<chat_id>.md`)
  Future<List<ChatRoom>> loadChats() async {
    final dir = await _chatsDir();
    final chats = <ChatRoom>[];
    await for (final entity in dir.list()) {
      if (entity is! File || !entity.path.endsWith('.md')) continue;
      try {
        final raw = await entity.readAsString();
        final room = _parseChatMarkdown(raw);
        if (room != null) chats.add(room);
      } catch (_) {
        // Ignore unreadable or non-app markdown files.
      }
    }
    return chats;
  }

  Future<void> saveChat(
    ChatRoom room,
    Map<String, AiPlatform> platformsByUid,
  ) async {
    final file = await _chatFile(room.id);
    final readableMarkdown = MarkdownExporter.exportChat(room, platformsByUid);
    final payloadJson = jsonEncode(room.toJson());
    final fullContent =
        '$readableMarkdown\n\n$_chatDataMarkerStart$payloadJson$_chatDataMarkerEnd\n';
    await _atomicWrite(file, fullContent);
  }

  Future<void> saveAllChats(
    List<ChatRoom> chats,
    Map<String, AiPlatform> platformsByUid,
  ) async {
    for (final room in chats) {
      await saveChat(room, platformsByUid);
    }
  }

  Future<void> deleteChatFile(String chatId) async {
    final file = await _chatFile(chatId);
    if (await file.exists()) {
      await file.delete();
    }
  }

  Future<void> clearAllChats() async {
    final dir = await _chatsDir();
    await for (final entity in dir.list()) {
      if (entity is File && entity.path.endsWith('.md')) {
        await entity.delete();
      }
    }
  }

  ChatRoom? _parseChatMarkdown(String raw) {
    final start = raw.lastIndexOf(_chatDataMarkerStart);
    if (start == -1) return null;
    final jsonStart = start + _chatDataMarkerStart.length;
    final end = raw.indexOf(_chatDataMarkerEnd, jsonStart);
    if (end == -1) return null;
    final jsonStr = raw.substring(jsonStart, end).trim();
    final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
    return ChatRoom.fromJson(decoded);
  }

  
  // App Settings (`settings.json`)
  Future<AppSettings> loadSettings() async {
    final file = await _settingsFile();
    if (!await file.exists()) return const AppSettings();
    try {
      return AppSettings.fromJson(
        jsonDecode(await file.readAsString()) as Map<String, dynamic>,
      );
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings settings) async {
    final file = await _settingsFile();
    await _atomicWrite(
      file,
      const JsonEncoder.withIndent('  ').convert(settings.toJson()),
    );
  }

  Future<void> _atomicWrite(File target, String content) async {
    await target.parent.create(recursive: true);
    final tmp = File('${target.path}.tmp');
    await tmp.writeAsString(content);
    await tmp.rename(target.path);
  }
}
