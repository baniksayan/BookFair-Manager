import 'dart:io';

import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class FileExportService {
  const FileExportService();

  /// Writes binary bytes (PDF, Excel, etc.) to a file and returns its path.
  Future<String> saveExportBytes({
    required List<int> bytes,
    required String fileName,
  }) async {
    final sanitizedFileName = _sanitizeFileName(fileName);
    final directory = await _getExportDirectory();
    final filePath = '${directory.path}/$sanitizedFileName';
    final file = File(filePath);
    await file.writeAsBytes(bytes, flush: true);
    return filePath;
  }

  /// Writes text content (CSV, TXT) to a file and returns its path.
  Future<String> saveExportText({
    required String content,
    required String fileName,
  }) async {
    final sanitizedFileName = _sanitizeFileName(fileName);
    final directory = await _getExportDirectory();
    final filePath = '${directory.path}/$sanitizedFileName';
    final file = File(filePath);
    await file.writeAsString(content, flush: true);
    return filePath;
  }

  /// Shares a file via the system share sheet (WhatsApp, Email, Drive, etc.).
  Future<ShareResult> shareFile({
    required String filePath,
    String? subject,
    String? text,
  }) async {
    return SharePlus.instance.share(
      ShareParams(files: [XFile(filePath)], subject: subject, text: text),
    );
  }

  /// Shares raw text directly (e.g. for monospaced receipt text via WhatsApp).
  Future<ShareResult> shareText({required String text, String? subject}) async {
    return SharePlus.instance.share(ShareParams(text: text, subject: subject));
  }

  /// Opens the file using the device's default application viewer (PDF viewer, Excel viewer, etc.).
  Future<OpenResult> openFile(String filePath) async {
    return OpenFilex.open(filePath);
  }

  Future<Directory> _getExportDirectory() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final exportDir = Directory('${dir.path}/exports');
      if (!await exportDir.exists()) {
        await exportDir.create(recursive: true);
      }
      return exportDir;
    } catch (_) {
      // Fallback for desktop/testing
      final tempDir = Directory.systemTemp;
      final exportDir = Directory('${tempDir.path}/bookfair_manager_exports');
      if (!await exportDir.exists()) {
        await exportDir.create(recursive: true);
      }
      return exportDir;
    }
  }

  String _sanitizeFileName(String name) {
    return name
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
        .replaceAll(' ', '_')
        .replaceAll(RegExp(r'_+'), '_');
  }
}
