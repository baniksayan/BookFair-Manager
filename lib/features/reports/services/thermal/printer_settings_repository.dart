import 'dart:convert';

import 'package:hive/hive.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_constants.dart';
import 'printer_models.dart';

abstract class PrinterSettingsRepository {
  Future<PrinterConfig> getPrinterConfig();
  Future<void> savePrinterConfig(PrinterConfig config);
  Future<void> resetPrinterConfig();
}

class PrinterSettingsRepositoryImpl implements PrinterSettingsRepository {
  const PrinterSettingsRepositoryImpl({AppDatabase? db})
    : _db = db ?? const AppDatabase();

  final AppDatabase _db;
  static const String _key = 'saved_printer_config';

  Box<dynamic> _getBox() {
    if (Hive.isBoxOpen(DatabaseConstants.metadataBox)) {
      return Hive.box<dynamic>(DatabaseConstants.metadataBox);
    }
    return _db.metadata;
  }

  @override
  Future<PrinterConfig> getPrinterConfig() async {
    try {
      final box = _getBox();
      final raw = box.get(_key);
      if (raw == null) {
        return const PrinterConfig();
      }
      if (raw is Map) {
        return PrinterConfig.fromMap(Map<String, dynamic>.from(raw));
      }
      if (raw is String) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          return PrinterConfig.fromMap(decoded);
        }
      }
    } catch (_) {
      // Fallback to default
    }
    return const PrinterConfig();
  }

  @override
  Future<void> savePrinterConfig(PrinterConfig config) async {
    final box = _getBox();
    await box.put(_key, config.toMap());
  }

  @override
  Future<void> resetPrinterConfig() async {
    final box = _getBox();
    await box.delete(_key);
  }
}
