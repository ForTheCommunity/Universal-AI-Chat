import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:uuid/uuid.dart';

import '../models/chat_attachment.dart';


class FilePickerService {
  static const int maxAttachmentBytes = 8 * 1024 * 1024; // 8 MB
  static const _uuid = Uuid();

  /// Picks one or more files (images, documents, code, etc.) across all platforms.
  /// Returns accepted [ChatAttachment]s and any skipped filenames (e.g. > 8 MB).
  Future<({List<ChatAttachment> attachments, List<String> skipped})>
      pickAttachments({bool imagesOnly = false}) async {
    final files = await FilePicker.pickFiles(
      dialogTitle: imagesOnly ? 'Select Images' : 'Select Files',
      type: imagesOnly ? FileType.image : FileType.any,
    );
    if (files.isEmpty) {
      return (attachments: const <ChatAttachment>[], skipped: const <String>[]);
    }

    final attachments = <ChatAttachment>[];
    final skipped = <String>[];

    for (final file in files) {
      final sizeHint = file.lengthSync() ?? await file.length();
      if (sizeHint != null && sizeHint > maxAttachmentBytes) {
        skipped.add('${file.name} (exceeds 8 MB)');
        continue;
      }

      final bytes = await file.readAsBytes();
      if (bytes.length > maxAttachmentBytes) {
        skipped.add('${file.name} (exceeds 8 MB)');
        continue;
      }

      attachments.add(
        ChatAttachment(
          id: _uuid.v4(),
          name: file.name,
          mimeType: guessMimeType(file.extension ?? _extensionOf(file.name)),
          base64Data: base64Encode(bytes),
          sizeBytes: bytes.length,
        ),
      );
    }

    return (attachments: attachments, skipped: skipped);
  }

  /// Saves Markdown text via `file_picker`'s native save dialog across all platforms.
  /// Returns a displayable path/URI, or `null` if the user cancelled.
  Future<String?> saveMarkdownFile({
    required String suggestedFileName,
    required String markdownContent,
  }) async {
    final safeName = suggestedFileName
        .replaceAll(RegExp(r'[^a-zA-Z0-9._-]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final baseName = safeName.isEmpty ? 'chat_export' : safeName;
    final fileName = baseName.endsWith('.md') ? baseName : '$baseName.md';

    final bytes = Uint8List.fromList(utf8.encode(markdownContent));
    final savedUri = await FilePicker.saveFile(
      dialogTitle: 'Export Chat as Markdown',
      fileName: fileName,
      mimeType: 'text/markdown',
      bytes: bytes,
      linuxOptions: const LinuxOptions(saveExtensions: ['md']),
      windowsOptions: const WindowsOptions(saveExtensions: ['md']),
      darwinOptions: const DarwinOptions(saveExtensions: ['md']),
    );

    if (savedUri == null) return null;
    if (savedUri.scheme == 'file') {
      return savedUri.toFilePath();
    }
    return savedUri.toString();
  }

  /// Saves any AI-generated or attached file (image, audio, video, document)
  /// to a user-selected location via `FilePicker.saveFile(...)`.
  Future<String?> saveAttachmentFile(ChatAttachment attachment) async {
    final bytes = Uint8List.fromList(base64Decode(attachment.base64Data));
    final ext = _extensionOf(attachment.name);
    final savedUri = await FilePicker.saveFile(
      dialogTitle: 'Save ${attachment.name}',
      fileName: attachment.name,
      mimeType: attachment.mimeType,
      bytes: bytes,
      linuxOptions: LinuxOptions(
        saveExtensions: ext != null ? [ext] : null,
      ),
      windowsOptions: WindowsOptions(
        saveExtensions: ext != null ? [ext] : null,
      ),
      darwinOptions: DarwinOptions(
        saveExtensions: ext != null ? [ext] : null,
      ),
    );
    if (savedUri == null) return null;
    if (savedUri.scheme == 'file') {
      return savedUri.toFilePath();
    }
    return savedUri.toString();
  }

  static String? _extensionOf(String name) {
    final dot = name.lastIndexOf('.');
    if (dot <= 0 || dot == name.length - 1) return null;
    return name.substring(dot + 1);
  }

  static String guessMimeType(String? ext) {
    return switch (ext?.toLowerCase()) {
      'png' => 'image/png',
      'jpg' || 'jpeg' => 'image/jpeg',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      'bmp' => 'image/bmp',
      'pdf' => 'application/pdf',
      'json' => 'application/json',
      'md' || 'markdown' => 'text/markdown',
      'csv' => 'text/csv',
      'html' || 'htm' => 'text/html',
      'xml' => 'application/xml',
      _ => 'text/plain',
    };
  }
}
