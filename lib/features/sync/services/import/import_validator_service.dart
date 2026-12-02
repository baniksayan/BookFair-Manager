import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_constants.dart';
import '../../domain/entities/sync_conflict.dart';
import '../../domain/models/exchange_manifest.dart';
import '../../domain/services/entity_json_serializer.dart';

class ImportPreviewResult {
  const ImportPreviewResult({
    required this.isValid,
    this.manifest,
    required this.packageBytesLength,
    required this.totalIncomingRecords,
    required this.newRecordsCount,
    required this.duplicateRecordsCount,
    required this.conflictingRecordsCount,
    required this.missingReferences,
    required this.validationErrors,
    required this.conflicts,
    required this.extractedData,
  });

  final bool isValid;
  final ExchangeManifest? manifest;
  final int packageBytesLength;
  final int totalIncomingRecords;
  final int newRecordsCount;
  final int duplicateRecordsCount;
  final int conflictingRecordsCount;
  final List<String> missingReferences;
  final List<String> validationErrors;
  final List<SyncConflict> conflicts;
  final Map<String, List<Map<String, dynamic>>> extractedData;
}

abstract class ImportValidatorService {
  Future<ImportPreviewResult> validateAndPreview(Uint8List packageBytes);
}

class ImportValidatorServiceImpl implements ImportValidatorService {
  ImportValidatorServiceImpl({
    AppDatabase? db,
    EntityJsonSerializer? serializer,
    this.maxTotalDecompressedBytes = 100 * 1024 * 1024, // 100 MB max
    this.maxSingleFileBytes = 25 * 1024 * 1024, // 25 MB max
    this.maxEntries = 1000,
  })  : _db = db ?? const AppDatabase(),
        _serializer = serializer ?? const EntityJsonSerializer();

  final AppDatabase _db;
  final EntityJsonSerializer _serializer;
  final int maxTotalDecompressedBytes;
  final int maxSingleFileBytes;
  final int maxEntries;

  @override
  Future<ImportPreviewResult> validateAndPreview(Uint8List packageBytes) async {
    final errors = <String>[];
    final missingRefs = <String>[];
    final conflicts = <SyncConflict>[];
    final extractedData = <String, List<Map<String, dynamic>>>{};

    if (packageBytes.isEmpty) {
      return ImportPreviewResult(
        isValid: false,
        packageBytesLength: 0,
        totalIncomingRecords: 0,
        newRecordsCount: 0,
        duplicateRecordsCount: 0,
        conflictingRecordsCount: 0,
        missingReferences: const [],
        validationErrors: const ['Package file is empty (0 bytes).'],
        conflicts: const [],
        extractedData: const {},
      );
    }

    // 1. Decode ZIP archive safely
    Archive archive;
    try {
      final decoder = ZipDecoder();
      archive = decoder.decodeBytes(packageBytes, verify: true);
    } catch (e) {
      return ImportPreviewResult(
        isValid: false,
        packageBytesLength: packageBytes.length,
        totalIncomingRecords: 0,
        newRecordsCount: 0,
        duplicateRecordsCount: 0,
        conflictingRecordsCount: 0,
        missingReferences: const [],
        validationErrors: ['Corrupted or invalid ZIP archive: $e'],
        conflicts: const [],
        extractedData: const {},
      );
    }

    // 2. Security validation: Check entry count and total size (Zip Bomb Protection)
    if (archive.length > maxEntries) {
      return ImportPreviewResult(
        isValid: false,
        packageBytesLength: packageBytes.length,
        totalIncomingRecords: 0,
        newRecordsCount: 0,
        duplicateRecordsCount: 0,
        conflictingRecordsCount: 0,
        missingReferences: const [],
        validationErrors: ['Archive exceeds safe entry limit ($maxEntries entries). Potential zip bomb rejected.'],
        conflicts: const [],
        extractedData: const {},
      );
    }

    int totalDecompressedBytes = 0;
    for (final file in archive) {
      // Path traversal check (Zip Slip Protection)
      final normName = file.name.replaceAll('\\', '/');
      if (normName.contains('../') || normName.startsWith('/') || normName.contains('/../')) {
        return ImportPreviewResult(
          isValid: false,
          packageBytesLength: packageBytes.length,
          totalIncomingRecords: 0,
          newRecordsCount: 0,
          duplicateRecordsCount: 0,
          conflictingRecordsCount: 0,
          missingReferences: const [],
          validationErrors: ['Zip slip attempt detected in entry: "${file.name}". Import rejected for security.'],
          conflicts: const [],
          extractedData: const {},
        );
      }

      if (file.size > maxSingleFileBytes) {
        return ImportPreviewResult(
          isValid: false,
          packageBytesLength: packageBytes.length,
          totalIncomingRecords: 0,
          newRecordsCount: 0,
          duplicateRecordsCount: 0,
          conflictingRecordsCount: 0,
          missingReferences: const [],
          validationErrors: ['Archive entry "${file.name}" exceeds single file size limit (25 MB).'],
          conflicts: const [],
          extractedData: const {},
        );
      }

      totalDecompressedBytes += file.size;
      if (totalDecompressedBytes > maxTotalDecompressedBytes) {
        return ImportPreviewResult(
          isValid: false,
          packageBytesLength: packageBytes.length,
          totalIncomingRecords: 0,
          newRecordsCount: 0,
          duplicateRecordsCount: 0,
          conflictingRecordsCount: 0,
          missingReferences: const [],
          validationErrors: ['Archive exceeds total uncompressed size limit (100 MB). Potential decompression bomb.'],
          conflicts: const [],
          extractedData: const {},
        );
      }
    }

    // 3. Extract and validate manifest.json
    final manifestFile = archive.findFile('manifest.json');
    if (manifestFile == null) {
      return ImportPreviewResult(
        isValid: false,
        packageBytesLength: packageBytes.length,
        totalIncomingRecords: 0,
        newRecordsCount: 0,
        duplicateRecordsCount: 0,
        conflictingRecordsCount: 0,
        missingReferences: const [],
        validationErrors: ['Missing required "manifest.json" in .bfmshare package.'],
        conflicts: const [],
        extractedData: const {},
      );
    }

    ExchangeManifest manifest;
    try {
      final manifestJson = jsonDecode(utf8.decode(manifestFile.content as List<int>));
      manifest = ExchangeManifest.fromJson(manifestJson as Map<String, dynamic>);
    } catch (e) {
      return ImportPreviewResult(
        isValid: false,
        packageBytesLength: packageBytes.length,
        totalIncomingRecords: 0,
        newRecordsCount: 0,
        duplicateRecordsCount: 0,
        conflictingRecordsCount: 0,
        missingReferences: const [],
        validationErrors: ['Malformed manifest.json: $e'],
        conflicts: const [],
        extractedData: const {},
      );
    }

    // 4. Schema version compatibility check
    if (manifest.sourceSchemaVersion > DatabaseConstants.currentSchemaVersion) {
      errors.add(
        'Package was exported from newer schema version (${manifest.sourceSchemaVersion}). '
        'This client supports up to version ${DatabaseConstants.currentSchemaVersion}. Please update BookFair Manager.',
      );
    }

    // 5. Verify Checksums
    for (final file in archive) {
      if (file.isFile && file.name != 'manifest.json' && file.name != 'integrity/checksums.json') {
        final expectedHash = manifest.fileChecksums[file.name];
        if (expectedHash != null) {
          final actualHash = sha256.convert(file.content as List<int>).toString();
          if (expectedHash != actualHash) {
            errors.add('Checksum mismatch for file "${file.name}". File may be tampered or corrupted.');
          }
        }
      }
    }

    if (errors.isNotEmpty) {
      return ImportPreviewResult(
        isValid: false,
        manifest: manifest,
        packageBytesLength: packageBytes.length,
        totalIncomingRecords: 0,
        newRecordsCount: 0,
        duplicateRecordsCount: 0,
        conflictingRecordsCount: 0,
        missingReferences: const [],
        validationErrors: errors,
        conflicts: const [],
        extractedData: const {},
      );
    }

    // 6. Extract data files into structured JSON maps
    for (final file in archive) {
      if (file.isFile && file.name.startsWith('data/') && file.name.endsWith('.json')) {
        final entityKey = file.name.replaceFirst('data/', '').replaceFirst('.json', '');
        try {
          final contentStr = utf8.decode(file.content as List<int>);
          final decoded = jsonDecode(contentStr);
          if (decoded is List) {
            extractedData[entityKey] = decoded.cast<Map<String, dynamic>>();
          }
        } catch (e) {
          errors.add('Failed to parse entity JSON in "${file.name}": $e');
        }
      }
    }

    // 7. Audit records: compute new vs duplicate vs conflicting
    int totalIncoming = 0;
    int newRecords = 0;
    int duplicateRecords = 0;

    for (final entry in extractedData.entries) {
      final entityType = entry.key;
      final records = entry.value;
      totalIncoming += records.length;

      for (final record in records) {
        final id = record['id'] as String?;
        if (id == null) continue;

        final conflict = _inspectRecordConflict(
          manifest: manifest,
          entityType: entityType,
          incomingJson: record,
        );

        if (conflict != null) {
          conflicts.add(conflict);
        } else if (_isRecordPresentLocally(entityType, id)) {
          duplicateRecords++;
        } else {
          newRecords++;
        }
      }
    }

    // 8. Missing reference inspection
    _inspectMissingReferences(extractedData, missingRefs);

    return ImportPreviewResult(
      isValid: errors.isEmpty,
      manifest: manifest,
      packageBytesLength: packageBytes.length,
      totalIncomingRecords: totalIncoming,
      newRecordsCount: newRecords,
      duplicateRecordsCount: duplicateRecords,
      conflictingRecordsCount: conflicts.length,
      missingReferences: missingRefs,
      validationErrors: errors,
      conflicts: conflicts,
      extractedData: extractedData,
    );
  }

  bool _isRecordPresentLocally(String entityType, String id) {
    switch (entityType) {
      case 'book_fairs':
        return _db.bookFairs.containsKey(id);
      case 'partners':
        return _db.partners.containsKey(id);
      case 'investments':
        return _db.investments.containsKey(id);
      case 'books':
        return _db.books.containsKey(id);
      case 'suppliers':
        return _db.suppliers.containsKey(id);
      case 'purchase_batches':
        return _db.purchaseBatches.containsKey(id);
      case 'purchase_items':
        return _db.purchaseItems.containsKey(id);
      case 'stock_movements':
        return _db.stockMovements.containsKey(id);
      case 'expense_categories':
        return _db.expenseCategories.containsKey(id);
      case 'expenses':
        return _db.expenses.containsKey(id);
      case 'cashbook_accounts':
        return _db.cashbookAccounts.containsKey(id);
      case 'account_transactions':
        return _db.accountTransactions.containsKey(id);
      case 'payment_records':
        return _db.paymentRecords.containsKey(id);
      case 'sales_receipts':
        return _db.salesReceipts.containsKey(id);
      case 'sale_items':
        return _db.saleItems.containsKey(id);
      case 'partner_loans':
        return _db.partnerLoans.containsKey(id);
      case 'partner_settlements':
        return _db.partnerSettlements.containsKey(id);
      case 'profit_sharing_agreements':
        return _db.profitSharingAgreements.containsKey(id);
      case 'cash_reconciliations':
        return _db.dailyCashReconciliations.containsKey(id);
      case 'inventory_transfers':
        return _db.inventoryTransfers.containsKey(id);
      case 'fair_closing_snapshots':
        return _db.fairClosingSnapshots.containsKey(id);
      default:
        return false;
    }
  }

  SyncConflict? _inspectRecordConflict({
    required ExchangeManifest manifest,
    required String entityType,
    required Map<String, dynamic> incomingJson,
  }) {
    final id = incomingJson['id'] as String?;
    if (id == null) return null;

    final fairId = incomingJson['fairId'] as String?;

    // Check if the fair is already finalized/closed locally
    if (fairId != null && _isFairClosedLocally(fairId)) {
      if (entityType == 'sales_receipts' || entityType == 'expenses' || entityType == 'purchase_batches') {
        if (!_isRecordPresentLocally(entityType, id)) {
          return SyncConflict(
            conflictId: 'conf_${DateTime.now().millisecondsSinceEpoch}_$id',
            packageId: manifest.packageId,
            entityType: entityType,
            entityId: id,
            conflictType: SyncConflictType.closedFairMutation,
            fairId: fairId,
            sourceDeviceId: manifest.sourceDeviceId,
            localValueJson: jsonEncode({'closed': true, 'fairId': fairId}),
            incomingValueJson: jsonEncode(incomingJson),
            status: SyncConflictStatus.quarantined,
            detectedAt: DateTime.now().toUtc(),
          );
        }
      }
    }

    // Append-only financial records: Sales receipts, Payments, Transactions, Settlements
    if (entityType == 'sales_receipts') {
      final local = _db.salesReceipts.get(id);
      if (local != null) {
        final incomingTotal = incomingJson['totalAmountPaise'] as int?;
        if (incomingTotal != null && incomingTotal != local.totalAmountPaise) {
          return SyncConflict(
            conflictId: 'conf_${DateTime.now().millisecondsSinceEpoch}_$id',
            packageId: manifest.packageId,
            entityType: entityType,
            entityId: id,
            conflictType: SyncConflictType.financialContentMismatch,
            fairId: fairId,
            sourceDeviceId: manifest.sourceDeviceId,
            localValueJson: jsonEncode(_serializer.serializeSaleReceipt(local.toEntity())),
            incomingValueJson: jsonEncode(incomingJson),
            status: SyncConflictStatus.quarantined,
            detectedAt: DateTime.now().toUtc(),
          );
        }
      }
    } else if (entityType == 'partner_settlements') {
      // Check duplicate settlement for same partner and fair
      final partnerId = incomingJson['partnerId'] as String?;
      if (fairId != null && partnerId != null) {
        final existing = _db.partnerSettlements.values
            .where((s) => s.fairId == fairId && s.partnerId == partnerId && s.id != id)
            .toList();
        if (existing.isNotEmpty) {
          return SyncConflict(
            conflictId: 'conf_${DateTime.now().millisecondsSinceEpoch}_$id',
            packageId: manifest.packageId,
            entityType: entityType,
            entityId: id,
            conflictType: SyncConflictType.duplicateSettlementAttempt,
            fairId: fairId,
            sourceDeviceId: manifest.sourceDeviceId,
            localValueJson: jsonEncode(_serializer.serializePartnerSettlement(existing.first.toEntity())),
            incomingValueJson: jsonEncode(incomingJson),
            status: SyncConflictStatus.quarantined,
            detectedAt: DateTime.now().toUtc(),
          );
        }
      }
    } else if (entityType == 'fair_closing_snapshots') {
      final local = _db.fairClosingSnapshots.get(id);
      if (local != null) {
        final localMetrics = local.financialMetricsJson;
        final inMetrics = incomingJson['financialMetricsJson'] as String? ?? '';
        if (localMetrics != inMetrics) {
          return SyncConflict(
            conflictId: 'conf_${manifest.packageId}_${entityType}_$id',
            packageId: manifest.packageId,
            entityType: entityType,
            entityId: id,
            conflictType: SyncConflictType.closingSnapshotMismatch,
            fairId: fairId,
            sourceDeviceId: manifest.sourceDeviceId,
            localValueJson: localMetrics,
            incomingValueJson: inMetrics,
            status: SyncConflictStatus.quarantined,
            detectedAt: DateTime.now().toUtc(),
          );
        }
      }
    } else {
      // Check mutable master & financial entities for content divergence
      final localJson = _serializeLocalMutableEntity(entityType, id);
      if (localJson != null && !_jsonEqualsCanonical(localJson, incomingJson)) {
        final isFinancialEntity =
            entityType == 'expenses' ||
            entityType == 'investments' ||
            entityType == 'purchase_batches' ||
            entityType == 'partner_loans';
        return SyncConflict(
          conflictId: 'conf_${manifest.packageId}_${entityType}_$id',
          packageId: manifest.packageId,
          entityType: entityType,
          entityId: id,
          conflictType: isFinancialEntity
              ? SyncConflictType.financialContentMismatch
              : SyncConflictType.mutableConcurrentEdit,
          fairId: fairId,
          sourceDeviceId: manifest.sourceDeviceId,
          localValueJson: jsonEncode(localJson),
          incomingValueJson: jsonEncode(incomingJson),
          status: SyncConflictStatus.quarantined,
          detectedAt: DateTime.now().toUtc(),
        );
      }
    }

    return null;
  }

  Map<String, dynamic>? _serializeLocalMutableEntity(
    String entityType,
    String id,
  ) {
    switch (entityType) {
      case 'book_fairs':
        final m = _db.bookFairs.get(id);
        return m != null ? _serializer.serializeBookFair(m.toEntity()) : null;
      case 'partners':
        final m = _db.partners.get(id);
        return m != null ? _serializer.serializePartner(m.toEntity()) : null;
      case 'investments':
        final m = _db.investments.get(id);
        return m != null ? _serializer.serializeInvestment(m.toEntity()) : null;
      case 'books':
        final m = _db.books.get(id);
        return m != null ? _serializer.serializeBook(m.toEntity()) : null;
      case 'suppliers':
        final m = _db.suppliers.get(id);
        return m != null ? _serializer.serializeSupplier(m.toEntity()) : null;
      case 'purchase_batches':
        final m = _db.purchaseBatches.get(id);
        return m != null
            ? _serializer.serializePurchaseBatch(m.toEntity())
            : null;
      case 'expenses':
        final m = _db.expenses.get(id);
        return m != null ? _serializer.serializeExpense(m.toEntity()) : null;
      case 'partner_loans':
        final m = _db.partnerLoans.get(id);
        return m != null ? _serializer.serializePartnerLoan(m.toEntity()) : null;
      case 'profit_sharing_agreements':
        final m = _db.profitSharingAgreements.get(id);
        return m != null
            ? _serializer.serializeProfitSharingAgreement(m.toEntity())
            : null;
      default:
        return null;
    }
  }

  bool _jsonEqualsCanonical(
    Map<String, dynamic> a,
    Map<String, dynamic> b,
  ) {
    const ignoredKeys = {'updatedAt', 'createdAt', 'closedAt'};
    final keys = {...a.keys, ...b.keys}
      ..removeWhere(ignoredKeys.contains);
    for (final k in keys) {
      if (!_dynamicEquals(a[k], b[k])) return false;
    }
    return true;
  }

  bool _dynamicEquals(dynamic a, dynamic b) {
    if (a == b) return true;
    if (a is num && b is num) return a.toDouble() == b.toDouble();
    if (a is Map && b is Map) {
      if (a.length != b.length) return false;
      for (final k in a.keys) {
        if (!b.containsKey(k) || !_dynamicEquals(a[k], b[k])) return false;
      }
      return true;
    }
    if (a is List && b is List) {
      if (a.length != b.length) return false;
      for (int i = 0; i < a.length; i++) {
        if (!_dynamicEquals(a[i], b[i])) return false;
      }
      return true;
    }
    return false;
  }

  bool _isFairClosedLocally(String fairId) {
    return _db.fairClosingSnapshots.values.any((s) => s.fairId == fairId && !s.isReopened);
  }

  void _inspectMissingReferences(
    Map<String, List<Map<String, dynamic>>> extractedData,
    List<String> missingRefs,
  ) {
    final availableFairIds = <String>{
      ..._db.bookFairs.keys.cast<String>(),
      ...?extractedData['book_fairs']?.map((f) => f['id'] as String),
    };

    final availableBookIds = <String>{
      ..._db.books.keys.cast<String>(),
      ...?extractedData['books']?.map((b) => b['id'] as String),
    };

    // Check partner fairs
    for (final p in extractedData['partners'] ?? <Map<String, dynamic>>[]) {
      final fId = p['fairId'] as String?;
      if (fId != null && !availableFairIds.contains(fId)) {
        missingRefs.add('Partner "${p['fullName']}" references missing Fair "$fId"');
      }
    }

    // Check purchase item books
    for (final pi in extractedData['purchase_items'] ?? <Map<String, dynamic>>[]) {
      final bId = pi['bookId'] as String?;
      if (bId != null && !availableBookIds.contains(bId)) {
        missingRefs.add('PurchaseItem references missing Book "$bId"');
      }
    }
  }
}
