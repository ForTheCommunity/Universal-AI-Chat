import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:universal_ai_chat/app.dart';
import 'package:universal_ai_chat/bloc/app_bloc.dart';
import 'package:universal_ai_chat/bloc/app_state.dart';
import 'package:universal_ai_chat/models/ai_platform.dart';
import 'package:universal_ai_chat/models/chat_models.dart';
import 'package:universal_ai_chat/models/provider_type.dart';
import 'package:universal_ai_chat/services/credentials_vault.dart';
import 'package:universal_ai_chat/services/markdown_export.dart';
import 'package:universal_ai_chat/services/storage_service.dart';
import 'package:universal_ai_chat/services/tools/agent_tool.dart';

void main() {
  testWidgets('Prompts to create PIN, then shows onboarding and workspace',
      (WidgetTester tester) async {
    final tempDir = await Directory.systemTemp.createTemp('uac_widget_test_');
    addTearDown(() => tempDir.delete(recursive: true));

    // Use low PBKDF2 iterations in widget test so pumpAndSettle completes fast.
    final storage = StorageService(
      baseDirOverride: tempDir,
      vault: CredentialsVault(pbkdf2Iterations: 1000),
    );
    final bloc = AppBloc(storage: storage);
    addTearDown(bloc.close);

    await tester.pumpWidget(UniversalAiChatApp(bloc: bloc));
    await tester.runAsync(() async {
      if (bloc.state.vaultStatus != VaultStatus.needsSetup) {
        await bloc.stream
            .firstWhere((s) => s.vaultStatus == VaultStatus.needsSetup);
      }
    });
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('Protect Your API Keys'), findsOneWidget);

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '1234');
    await tester.enterText(fields.at(1), '1234');
    await tester.tap(find.text('Encrypt & Continue'));
    await tester.runAsync(() async {
      if (bloc.state.vaultStatus != VaultStatus.unlocked) {
        await bloc.stream
            .firstWhere((s) => s.vaultStatus == VaultStatus.unlocked);
      }
    });
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('Universal AI Chat'), findsOneWidget);
    expect(find.text('Start Chatting'), findsOneWidget);

    final skipFinder = find.text('Skip for now');
    await tester.ensureVisible(skipFinder);
    await tester.pumpAndSettle();
    await tester.tap(skipFinder);
    await tester.pumpAndSettle();

    expect(find.text('Connect your first AI provider'), findsOneWidget);
  });

  test(
      'StorageService encrypts API keys in credentials.enc and saves per-chat .md files',
      () async {
    final tempDir = await Directory.systemTemp.createTemp('uac_storage_test_');
    addTearDown(() => tempDir.delete(recursive: true));

    final storage = StorageService(
      baseDirOverride: tempDir,
      vault: CredentialsVault(pbkdf2Iterations: 1000),
    );

    await storage.createVaultWithPin('9876');

    final platform = AiPlatform(
      uid: 'p1',
      name: 'Gemini',
      providerType: ProviderType.gemini,
      apiUrl: 'https://generativelanguage.googleapis.com/v1beta',
      apiKey: 'AIzaSy-SUPER-SECRET-KEY',
      model: 'gemini-2.5-flash',
    );
    await storage.savePlatforms([platform]);

    // Verify plaintext platforms.json does NOT contain the API key.
    final platformsRaw =
        await File('${tempDir.path}/platforms.json').readAsString();
    expect(platformsRaw, isNot(contains('AIzaSy-SUPER-SECRET-KEY')));

    // Verify credentials.enc exists and does NOT contain plaintext key.
    final credFile = File('${tempDir.path}/credentials.enc');
    expect(await credFile.exists(), isTrue);
    final credRaw = await credFile.readAsString();
    expect(credRaw, isNot(contains('AIzaSy-SUPER-SECRET-KEY')));

    // Verify per-chat Markdown file is created and readable.
    final now = DateTime(2026, 12, 27, 10, 0);
    final chat = ChatRoom(
      id: 'chat-alpha',
      title: 'Per-Chat Markdown Test',
      platformUids: ['p1'],
      createdAt: now,
      updatedAt: now,
      messages: [
        ChatMessage(
          id: 'm1',
          turnId: 't1',
          content: 'Hello from file storage!',
          createdAt: now,
        ),
      ],
    );
    await storage.saveChat(chat, {'p1': platform});

    final chatMdFile = File('${tempDir.path}/chats/chat-alpha.md');
    expect(await chatMdFile.exists(), isTrue);
    final chatMdContent = await chatMdFile.readAsString();
    expect(chatMdContent, contains('# Per-Chat Markdown Test'));
    expect(chatMdContent, contains('Hello from file storage!'));

    // Re-open with a fresh StorageService instance and verify PIN protection.
    final storage2 = StorageService(
      baseDirOverride: tempDir,
      vault: CredentialsVault(pbkdf2Iterations: 1000),
    );
    await expectLater(
      storage2.unlockVaultWithPin('0000'),
      throwsA(isA<InvalidPinException>()),
    );
    await storage2.unlockVaultWithPin('9876');

    final loadedPlatforms = await storage2.loadPlatforms();
    expect(loadedPlatforms.single.apiKey, equals('AIzaSy-SUPER-SECRET-KEY'));

    final loadedChats = await storage2.loadChats();
    expect(loadedChats.length, equals(1));
    expect(loadedChats.single.id, equals('chat-alpha'));
    expect(
      loadedChats.single.messages.single.content,
      equals('Hello from file storage!'),
    );
  });

  test('MarkdownExporter excludes secrets and includes messages & thoughts',
      () {
    final platform = AiPlatform(
      uid: 'p1',
      name: 'Claude',
      providerType: ProviderType.anthropic,
      apiUrl: 'https://api.anthropic.com/v1',
      apiKey: 'sk-ant-super-secret-key',
      model: 'claude-sonnet-4-20250514',
    );
    final now = DateTime(2026, 12, 26, 12, 0);
    final room = ChatRoom(
      id: 'c1',
      title: 'Architecture Review',
      platformUids: ['p1'],
      createdAt: now,
      updatedAt: now,
      messages: [
        ChatMessage(
          id: 'm1',
          turnId: 't1',
          content: 'Hello Claude!',
          createdAt: now,
        ),
        ChatMessage(
          id: 'm2',
          turnId: 't1',
          platformUid: 'p1',
          platformNameSnapshot: 'Claude',
          modelSnapshot: 'claude-sonnet-4-20250514',
          thoughts: 'Thinking carefully...',
          content: 'Hello! How can I help?',
          createdAt: now,
        ),
      ],
    );

    final md = MarkdownExporter.exportChat(room, {'p1': platform});
    expect(md, contains('# Architecture Review'));
    expect(md, contains('Hello Claude!'));
    expect(md, contains('Thinking carefully...'));
    expect(md, contains('Hello! How can I help?'));
    expect(md, isNot(contains('sk-ant-super-secret-key')));
  });

  test('BuiltInTools current_datetime works and read_url blocks localhost',
      () async {
    final nowJson = BuiltInTools.runCurrentDateTime();
    expect(nowJson, contains('utc_iso'));

    await expectLater(
      BuiltInTools.runReadUrl('http://127.0.0.1:8080/secret'),
      throwsA(isA<Exception>()),
    );
    await expectLater(
      BuiltInTools.runReadUrl('http://169.254.169.254/latest/meta-data/'),
      throwsA(isA<Exception>()),
    );

    const sampleDdgHtml = '''
      <html><body><table>
        <tr><td><a class="result-link" href="//duckduckgo.com/l/?uddg=https%3A%2F%2Fflutter.dev%2Fdocs">Flutter Docs &amp; Guides</a></td></tr>
        <tr><td class="result-snippet">Build apps for any screen with Flutter.</td></tr>
      </table></body></html>
    ''';
    final parsed = BuiltInTools.parseDuckDuckGoLiteHtml(sampleDdgHtml);
    expect(parsed.length, equals(1));
    expect(parsed.first['title'], equals('Flutter Docs & Guides'));
    expect(parsed.first['url'], equals('https://flutter.dev/docs'));
    expect(
      parsed.first['snippet'],
      equals('Build apps for any screen with Flutter.'),
    );

    const samplePageHtml = '''
      <html>
        <head><title>Demo Page</title><style>body { color: red; }</style></head>
        <body><script>alert(1)</script><h1>Hello</h1><p>World &amp; Friends</p></body>
      </html>
    ''';
    final extracted = BuiltInTools.extractReadableTextFromHtml(samplePageHtml);
    expect(extracted, contains('Demo Page'));
    expect(extracted, contains('Hello'));
    expect(extracted, contains('World & Friends'));
    expect(extracted, isNot(contains('alert(1)')));
  });
}
