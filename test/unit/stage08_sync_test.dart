import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bookfair_manager/core/database/app_database.dart';
import 'package:bookfair_manager/core/database/database_initializer.dart';
import 'package:bookfair_manager/features/book_fairs/data/models/book_fair_model.dart';
import 'package:bookfair_manager/features/book_fairs/data/models/partner_model.dart';
import 'package:bookfair_manager/features/book_fairs/domain/entities/book_fair.dart';
import 'package:bookfair_manager/features/book_fairs/domain/entities/partner.dart';
import 'package:bookfair_manager/features/cashbook/data/models/account_transaction_model.dart';
import 'package:bookfair_manager/features/cashbook/data/models/cashbook_account_model.dart';
import 'package:bookfair_manager/features/cashbook/domain/entities/account_transaction.dart';
import 'package:bookfair_manager/features/cashbook/domain/entities/cashbook_account.dart';
import 'package:bookfair_manager/features/inventory/data/models/book_model.dart';
import 'package:bookfair_manager/features/inventory/data/models/stock_movement_model.dart';
import 'package:bookfair_manager/features/inventory/domain/entities/book.dart';
import 'package:bookfair_manager/features/inventory/domain/entities/stock_movement.dart';
import 'package:bookfair_manager/features/sales/data/models/sale_item_model.dart';
import 'package:bookfair_manager/features/sales/data/models/sale_receipt_model.dart';
import 'package:bookfair_manager/features/sales/domain/entities/sale_item.dart';
import 'package:bookfair_manager/features/sales/domain/entities/sale_receipt.dart';
import 'package:bookfair_manager/features/sync/data/models/sync_conflict_model.dart';
import 'package:bookfair_manager/features/sync/domain/entities/exchange_package_log.dart';
import 'package:bookfair_manager/features/sync/domain/entities/sync_change.dart';
import 'package:bookfair_manager/features/sync/domain/entities/sync_conflict.dart';
import 'package:bookfair_manager/features/sync/domain/models/exchange_manifest.dart';
import 'package:bookfair_manager/features/sync/domain/repositories/sync_conflict_repository.dart';
import 'package:bookfair_manager/features/sync/domain/services/device_identity_service.dart';
import 'package:bookfair_manager/features/sync/domain/services/entity_json_serializer.dart';
import 'package:bookfair_manager/features/sync/domain/services/sync_change_tracker.dart';
import 'package:bookfair_manager/features/sync/services/export/data_exchange_export_service.dart';
import 'package:bookfair_manager/features/sync/services/import/import_validator_service.dart';
import 'package:bookfair_manager/features/sync/services/merge/entity_merge_engine.dart';

import '../test_helper.dart';

void main() {
  setUpAll(() async {
    await TestDatabaseHelper.setUpSuiteDatabase();
  });

  tearDownAll(() async {
    await TestDatabaseHelper.tearDownSuiteDatabase();
  });

  setUp(() async {
    await TestDatabaseHelper.resetDatabase();
  });

  const db = AppDatabase();
  const serializer = EntityJsonSerializer();

  group('Stage 08 — Device Identity Service Tests', () {
    test('creates and persists persistent device identity on first boot', () async {
      final service = DeviceIdentityServiceImpl(db: db);
      final identity1 = await service.getOrCreateDeviceIdentity();

      expect(identity1.deviceId.isNotEmpty, isTrue);
      expect(identity1.deviceName, contains('BookFair'));
      expect(identity1.schemaVersion, equals(8));

      // Subsequent read returns identical ID
      final identity2 = await service.getOrCreateDeviceIdentity();
      expect(identity2.deviceId, equals(identity1.deviceId));
      expect(identity2.deviceName, equals(identity1.deviceName));
    });

    test('updateDeviceName persists new custom display name', () async {
      final service = DeviceIdentityServiceImpl(db: db);
      await service.getOrCreateDeviceIdentity();

      final updated = await service.updateDeviceName('Counter 1 (Arjun)');
      expect(updated.deviceName, equals('Counter 1 (Arjun)'));

      final verified = await service.getOrCreateDeviceIdentity();
      expect(verified.deviceName, equals('Counter 1 (Arjun)'));
    });
  });

  group('Stage 08 — Sync Change Tracker Tests', () {
    test('tracks mutation with deterministic canonical SHA-256 hash', () async {
      final tracker = SyncChangeTrackerImpl(db: db);
      final change = await tracker.recordChange(
        entityType: 'books',
        entityId: 'book_track_1',
        operationType: SyncOperationType.create,
        fairId: 'fair_1',
        payload: {'title': 'Gitanjali', 'author': 'Rabindranath Tagore', 'price': 25000},
      );

      expect(change.changeId.isNotEmpty, isTrue);
      expect(change.originSequence, equals(1));
      expect(change.payloadHash.isNotEmpty, isTrue);
      expect(change.status, equals(SyncChangeStatus.committed));

      // Verifying sequence increment
      final change2 = await tracker.recordChange(
        entityType: 'books',
        entityId: 'book_track_2',
        operationType: SyncOperationType.create,
        fairId: 'fair_1',
        payload: {'title': 'Sanchayita', 'author': 'Kazi Nazrul Islam'},
      );
      expect(change2.originSequence, equals(2));

      // Fetch unexported changes
      final unexported = await tracker.getChanges(fairId: 'fair_1', status: SyncChangeStatus.committed);
      expect(unexported.length, equals(2));

      // Mark exported
      await tracker.markChangesExported([change.changeId]);
      final remaining = await tracker.getChanges(fairId: 'fair_1', status: SyncChangeStatus.committed);
      expect(remaining.length, equals(1));
      expect(remaining.first.changeId, equals(change2.changeId));
    });

    test('computeCanonicalHash produces identical SHA-256 regardless of key insertion order', () {
      final tracker = SyncChangeTrackerImpl(db: db);
      final map1 = {'zebra': 100, 'apple': 200, 'banana': 300};
      final map2 = {'banana': 300, 'zebra': 100, 'apple': 200};

      final hash1 = tracker.computeCanonicalHash(map1);
      final hash2 = tracker.computeCanonicalHash(map2);

      expect(hash1, equals(hash2));
    });
  });

  group('Stage 08 — Data Exchange Export Service Tests', () {
    test('exportFullBackup produces valid .bfmshare ZIP with all required structures', () async {
      final now = DateTime.now();
      final fair = BookFair(
        id: 'fair_export_1',
        name: 'Kolkata Book Fair 2026',
        location: 'Salt Lake',
        startDate: now,
        endDate: now.add(const Duration(days: 10)),
        estimatedBudgetPaise: 50000000,
        initialInvestmentPaise: 20000000,
        createdAt: now,
        updatedAt: now,
      );
      await db.bookFairs.put(fair.id, BookFairModel.fromEntity(fair));

      final exportService = DataExchangeExportServiceImpl(db: db);
      final zipBytes = await exportService.exportFullBackup();

      expect(zipBytes.isNotEmpty, isTrue);

      // Verify ZIP contents using Archive
      final archive = ZipDecoder().decodeBytes(zipBytes);
      final fileNames = archive.files.map((f) => f.name).toSet();

      expect(fileNames.contains('manifest.json'), isTrue);
      expect(fileNames.contains('metadata/export_info.json'), isTrue);
      expect(fileNames.contains('integrity/checksums.json'), isTrue);
      expect(fileNames.contains('data/book_fairs.json'), isTrue);
      expect(fileNames.contains('data/partners.json'), isTrue);
      expect(fileNames.contains('data/books.json'), isTrue);

      // Read manifest
      final manifestFile = archive.findFile('manifest.json')!;
      final manifestJson = jsonDecode(utf8.decode(manifestFile.content as List<int>)) as Map<String, dynamic>;
      final manifest = ExchangeManifest.fromJson(manifestJson);

      expect(manifest.packageFormatVersion, equals(1));
      expect(manifest.sourceSchemaVersion, equals(8));
      expect(manifest.exportType, equals(ExchangeExportType.fullBackup));
      expect(manifest.recordCounts['book_fairs'], equals(1));
    });

    test('exportSelectedFair isolates records strictly to requested fair', () async {
      final now = DateTime.now();
      final fair1 = BookFair(
        id: 'fair_sel_1',
        name: 'Fair One',
        location: 'Venue 1',
        startDate: now,
        endDate: now.add(const Duration(days: 5)),
        estimatedBudgetPaise: 10000000,
        initialInvestmentPaise: 5000000,
        createdAt: now,
        updatedAt: now,
      );
      final fair2 = BookFair(
        id: 'fair_sel_2',
        name: 'Fair Two',
        location: 'Venue 2',
        startDate: now,
        endDate: now.add(const Duration(days: 5)),
        estimatedBudgetPaise: 20000000,
        initialInvestmentPaise: 10000000,
        createdAt: now,
        updatedAt: now,
      );
      await db.bookFairs.put(fair1.id, BookFairModel.fromEntity(fair1));
      await db.bookFairs.put(fair2.id, BookFairModel.fromEntity(fair2));

      final exportService = DataExchangeExportServiceImpl(db: db);
      final zipBytes = await exportService.exportSelectedFair('fair_sel_1');

      final archive = ZipDecoder().decodeBytes(zipBytes);
      final fairsFile = archive.findFile('data/book_fairs.json')!;
      final fairsList = jsonDecode(utf8.decode(fairsFile.content as List<int>)) as List<dynamic>;

      expect(fairsList.length, equals(1));
      expect(fairsList.first['id'], equals('fair_sel_1'));
    });
  });

  group('Stage 08 — Import Validator & Security Tests', () {
    test('validateAndPreview accurately parses clean archive into Stage A preview', () async {
      final now = DateTime.now();
      final fair = BookFair(
        id: 'fair_imp_1',
        name: 'Siliguri Book Fair',
        location: 'Kanchanjunga Stadium',
        startDate: now,
        endDate: now.add(const Duration(days: 7)),
        estimatedBudgetPaise: 30000000,
        initialInvestmentPaise: 15000000,
        createdAt: now,
        updatedAt: now,
      );
      await db.bookFairs.put(fair.id, BookFairModel.fromEntity(fair));

      final exportService = DataExchangeExportServiceImpl(db: db);
      final zipBytes = await exportService.exportFullBackup();

      final validator = ImportValidatorServiceImpl(db: db);
      final preview = await validator.validateAndPreview(zipBytes);

      expect(preview.isValid, isTrue);
      expect(preview.manifest!.recordCounts['book_fairs'], equals(1));
      expect(preview.validationErrors.isEmpty, isTrue);
    });

    test('Zip Slip Defense: Rejects archive containing malicious path traversal entry', () async {
      final archive = Archive();
      final evilContent = utf8.encode('malicious content');
      archive.addFile(ArchiveFile('../../../etc/passwd', evilContent.length, evilContent));

      final zipEncoder = ZipEncoder();
      final evilZip = Uint8List.fromList(zipEncoder.encode(archive)!);

      final validator = ImportValidatorServiceImpl(db: db);
      final preview = await validator.validateAndPreview(evilZip);

      expect(preview.isValid, isFalse);
      expect(preview.validationErrors.any((e) => e.contains('Zip slip') || e.contains('path traversal') || e.contains('Security violation')), isTrue);
    });

    test('Checksum Defense: Detects altered data file and rejects package', () async {
      final now = DateTime.now();
      final fair = BookFair(
        id: 'fair_tamper_1',
        name: 'Dhaka Fair',
        location: 'Bangla Academy',
        startDate: now,
        endDate: now.add(const Duration(days: 7)),
        estimatedBudgetPaise: 10000000,
        initialInvestmentPaise: 5000000,
        createdAt: now,
        updatedAt: now,
      );
      await db.bookFairs.put(fair.id, BookFairModel.fromEntity(fair));

      final exportService = DataExchangeExportServiceImpl(db: db);
      final zipBytes = await exportService.exportFullBackup();

      // Tamper with data/book_fairs.json inside the archive
      final archive = ZipDecoder().decodeBytes(zipBytes);
      final newArchive = Archive();
      for (final file in archive.files) {
        if (file.name == 'data/book_fairs.json') {
          final tampered = utf8.encode('[{"id":"tampered_fair"}]');
          newArchive.addFile(ArchiveFile(file.name, tampered.length, tampered));
        } else {
          newArchive.addFile(file);
        }
      }

      final tamperedZip = Uint8List.fromList(ZipEncoder().encode(newArchive)!);

      final validator = ImportValidatorServiceImpl(db: db);
      final preview = await validator.validateAndPreview(tamperedZip);

      expect(preview.isValid, isFalse);
      expect(preview.validationErrors.any((e) => e.contains('checksum mismatch') || e.contains('Checksum')), isTrue);
    });
  });

  group('Stage 08 — Entity Merge Engine & Financial Invariants', () {
    test('Deduplication: Exact duplicate records are skipped without error or duplicate keys', () async {
      final now = DateTime(2026, 11, 24, 10, 0, 0);
      final partner = Partner(
        id: 'partner_dedup_1',
        fairId: 'fair_1',
        fullName: 'Buddhadeb Guha',
        role: PartnerRole.partner,
        joinedAt: now,
        createdAt: now,
        updatedAt: now,
      );
      await db.partners.put(partner.id, PartnerModel.fromEntity(partner));

      final manifest = ExchangeManifest(
        packageId: 'pkg_test_1',
        packageFormatVersion: 1,
        sourceAppVersion: '1.0.0',
        sourceSchemaVersion: 8,
        sourceDeviceId: 'dev_remote_1',
        sourceDeviceName: 'Counter 2',
        exportTimestampUtc: now,
        exportType: ExchangeExportType.incrementalUpdate,
        includedFairIds: ['fair_1'],
        includedEntityTypes: ['partners'],
        recordCounts: {'partners': 1},
        attachmentCount: 0,
        fileChecksums: {},
      );

      final preview = ImportPreviewResult(
        isValid: true,
        manifest: manifest,
        packageBytesLength: 100,
        totalIncomingRecords: 1,
        newRecordsCount: 0,
        duplicateRecordsCount: 1,
        conflictingRecordsCount: 0,
        missingReferences: [],
        validationErrors: [],
        conflicts: [],
        extractedData: {
          'partners': [serializer.serializePartner(partner)],
        },
      );

      final mergeEngine = EntityMergeEngineImpl(db: db);
      final result = await mergeEngine.mergePackageData(preview, resolvingUserId: 'Admin');

      expect(result.skippedDuplicatesCount, equals(1));
      expect(result.appliedRecordsCount, equals(0));
    });

    test('Mutable Record Conflict: Newer timestamp updates record cleanly', () async {
      final t1 = DateTime(2026, 11, 20, 10, 0);
      final t2 = DateTime(2026, 11, 20, 12, 0);

      final localPartner = Partner(
        id: 'partner_mut_1',
        fairId: 'fair_1',
        fullName: 'Sunil Gangopadhyay (Old)',
        role: PartnerRole.partner,
        joinedAt: t1,
        createdAt: t1,
        updatedAt: t1,
      );
      await db.partners.put(localPartner.id, PartnerModel.fromEntity(localPartner));

      final remotePartner = localPartner.copyWith(
        fullName: 'Sunil Gangopadhyay (Updated)',
        updatedAt: t2,
      );

      final manifest = ExchangeManifest(
        packageId: 'pkg_test_mut',
        packageFormatVersion: 1,
        sourceAppVersion: '1.0.0',
        sourceSchemaVersion: 8,
        sourceDeviceId: 'dev_remote_mut',
        sourceDeviceName: 'Device B',
        exportTimestampUtc: t2,
        exportType: ExchangeExportType.incrementalUpdate,
        includedFairIds: ['fair_1'],
        includedEntityTypes: ['partners'],
        recordCounts: {'partners': 1},
        attachmentCount: 0,
        fileChecksums: {},
      );

      final preview = ImportPreviewResult(
        isValid: true,
        manifest: manifest,
        packageBytesLength: 100,
        totalIncomingRecords: 1,
        newRecordsCount: 0,
        duplicateRecordsCount: 0,
        conflictingRecordsCount: 0,
        missingReferences: [],
        validationErrors: [],
        conflicts: [],
        extractedData: {
          'partners': [serializer.serializePartner(remotePartner)],
        },
      );

      final mergeEngine = EntityMergeEngineImpl(db: db);
      final result = await mergeEngine.mergePackageData(preview, resolvingUserId: 'Admin');

      expect(result.appliedRecordsCount, equals(1));
      final read = db.partners.get('partner_mut_1');
      expect(read?.fullName, equals('Sunil Gangopadhyay (Updated)'));
    });

    test('CRITICAL FINANCIAL INVARIANT: Incoming cached cashbook balances are rejected; balance is derived strictly from transactions', () async {
      final now = DateTime.now();
      // Setup local cashbook account with 0 opening balance
      final localAccount = CashbookAccount(
        id: 'acc_sync_1',
        fairId: 'fair_sync_1',
        accountName: 'Main Cash Drawer',
        accountType: 'cash',
        openingBalancePaise: 0,
        currentBalancePaise: 0,
        createdAt: now,
        updatedAt: now,
      );
      await db.cashbookAccounts.put(localAccount.id, CashbookAccountModel.fromEntity(localAccount));

      // Device B sends:
      // 1. Account with forged cached balance of ₹99,999.00 (9,999,900 paise)
      final incomingAccount = localAccount.copyWith(
        currentBalancePaise: 9999900,
        updatedAt: now.add(const Duration(minutes: 5)),
      );

      // 2. But actual transaction ledger in package has two transactions totaling ₹700.00:
      // +₹1,000.00 cash inflow and -₹300.00 cash outflow
      final tx1 = AccountTransaction(
        id: 'tx_sync_1',
        fairId: 'fair_sync_1',
        accountId: 'acc_sync_1',
        transactionType: 'sale',
        direction: 'inflow',
        amountPaise: 100000,
        transactionDate: now,
        referenceType: 'sale',
        description: 'POS Sale 1',
        createdAt: now,
      );
      final tx2 = AccountTransaction(
        id: 'tx_sync_2',
        fairId: 'fair_sync_1',
        accountId: 'acc_sync_1',
        transactionType: 'expense',
        direction: 'outflow',
        amountPaise: 30000,
        transactionDate: now.add(const Duration(minutes: 1)),
        referenceType: 'expense',
        description: 'Snacks expense',
        createdAt: now.add(const Duration(minutes: 1)),
      );

      final manifest = ExchangeManifest(
        packageId: 'pkg_fin_derive',
        packageFormatVersion: 1,
        sourceAppVersion: '1.0.0',
        sourceSchemaVersion: 8,
        sourceDeviceId: 'dev_b',
        sourceDeviceName: 'Counter 2',
        exportTimestampUtc: now,
        exportType: ExchangeExportType.incrementalUpdate,
        includedFairIds: ['fair_sync_1'],
        includedEntityTypes: ['cashbook_accounts', 'account_transactions'],
        recordCounts: {'cashbook_accounts': 1, 'account_transactions': 2},
        attachmentCount: 0,
        fileChecksums: {},
      );

      final preview = ImportPreviewResult(
        isValid: true,
        manifest: manifest,
        packageBytesLength: 100,
        totalIncomingRecords: 3,
        newRecordsCount: 2,
        duplicateRecordsCount: 0,
        conflictingRecordsCount: 0,
        missingReferences: [],
        validationErrors: [],
        conflicts: [],
        extractedData: {
          'cashbook_accounts': [serializer.serializeCashbookAccount(incomingAccount)],
          'account_transactions': [
            serializer.serializeAccountTransaction(tx1),
            serializer.serializeAccountTransaction(tx2),
          ],
        },
      );

      final mergeEngine = EntityMergeEngineImpl(db: db);
      final result = await mergeEngine.mergePackageData(preview, resolvingUserId: 'Admin');

      expect(result.appliedRecordsCount, greaterThanOrEqualTo(2));

      // Assert: Account balance MUST be reprojected from transactions (100,000 - 30,000 = 70,000 paise = ₹700.00)
      // and NOT the incoming forged 9,999,900 paise!
      final reprojectedAccount = db.cashbookAccounts.get('acc_sync_1')!;
      expect(
        reprojectedAccount.currentBalancePaise,
        equals(70000),
        reason: 'Cached balance from remote device must be discarded in favor of ledger reprojection',
      );
    });

    test('CRITICAL CONCURRENCY INVARIANT: Concurrent sales causing negative stock preserve all receipts and quarantine stock deficit conflict', () async {
      final now = DateTime.now();

      // Seed initial book with 5 copies
      final book = Book(
        id: 'book_concurrent_1',
        fairId: 'fair_conc_1',
        title: 'Feluda Samagra',
        author: 'Satyajit Ray',
        mrpPaise: 60000,
        defaultSellingPricePaise: 50000,
        openingStockQuantity: 5,
        createdAt: now,
        updatedAt: now,
      );
      await db.books.put(book.id, BookModel.fromEntity(book));

      // Device A records initial stock of 5
      final openingMv = StockMovement(
        id: 'sm_init_5',
        fairId: 'fair_conc_1',
        bookId: 'book_concurrent_1',
        quantity: 5,
        movementType: StockMovementType.openingStock,
        movementDate: now,
        createdAt: now,
      );
      await db.stockMovements.put(openingMv.id, StockMovementModel.fromEntity(openingMv));

      // Device A sells 4 copies locally
      final saleA = SaleReceipt(
        id: 'rcp_a_1',
        receiptNumber: 'RCP-A-001',
        fairId: 'fair_conc_1',
        subtotalAmountPaise: 200000,
        totalAmountPaise: 200000,
        createdAt: now,
      );
      final saleItemA = SaleItem(
        id: 'si_a_1',
        receiptId: 'rcp_a_1',
        bookId: 'book_concurrent_1',
        bookTitle: 'Feluda Samagra',
        quantity: 4,
        unitMrpPaise: 60000,
        unitSellingPricePaise: 50000,
        lineTotalPaise: 200000,
        unitCostPaise: 30000,
        lineCogsPaise: 120000,
        lineGrossProfitPaise: 80000,
        createdAt: now,
      );
      final mvA = StockMovement(
        id: 'sm_a_1',
        fairId: 'fair_conc_1',
        bookId: 'book_concurrent_1',
        quantity: 4,
        movementType: StockMovementType.saleOut,
        referenceId: 'rcp_a_1',
        movementDate: now,
        createdAt: now,
      );
      await db.salesReceipts.put(saleA.id, SaleReceiptModel.fromEntity(saleA));
      await db.saleItems.put(saleItemA.id, SaleItemModel.fromEntity(saleItemA));
      await db.stockMovements.put(mvA.id, StockMovementModel.fromEntity(mvA));

      // Now Device B arrives with a concurrent sale of 3 copies
      // Total sold: 4 + 3 = 7. Starting stock: 5. Net stock: -2 deficit!
      final saleB = SaleReceipt(
        id: 'rcp_b_1',
        receiptNumber: 'RCP-B-001',
        fairId: 'fair_conc_1',
        subtotalAmountPaise: 150000,
        totalAmountPaise: 150000,
        createdAt: now,
      );
      final saleItemB = SaleItem(
        id: 'si_b_1',
        receiptId: 'rcp_b_1',
        bookId: 'book_concurrent_1',
        bookTitle: 'Feluda Samagra',
        quantity: 3,
        unitMrpPaise: 60000,
        unitSellingPricePaise: 50000,
        lineTotalPaise: 150000,
        unitCostPaise: 30000,
        lineCogsPaise: 90000,
        lineGrossProfitPaise: 60000,
        createdAt: now,
      );
      final mvB = StockMovement(
        id: 'sm_b_1',
        fairId: 'fair_conc_1',
        bookId: 'book_concurrent_1',
        quantity: 3,
        movementType: StockMovementType.saleOut,
        referenceId: 'rcp_b_1',
        movementDate: now,
        createdAt: now,
      );

      final manifest = ExchangeManifest(
        packageId: 'pkg_concurrent_sales',
        packageFormatVersion: 1,
        sourceAppVersion: '1.0.0',
        sourceSchemaVersion: 8,
        sourceDeviceId: 'dev_b_concurrent',
        sourceDeviceName: 'Counter 2',
        exportTimestampUtc: now,
        exportType: ExchangeExportType.incrementalUpdate,
        includedFairIds: ['fair_conc_1'],
        includedEntityTypes: ['sales_receipts', 'sale_items', 'stock_movements'],
        recordCounts: {'sales_receipts': 1, 'sale_items': 1, 'stock_movements': 1},
        attachmentCount: 0,
        fileChecksums: {},
      );

      final preview = ImportPreviewResult(
        isValid: true,
        manifest: manifest,
        packageBytesLength: 100,
        totalIncomingRecords: 3,
        newRecordsCount: 3,
        duplicateRecordsCount: 0,
        conflictingRecordsCount: 0,
        missingReferences: [],
        validationErrors: [],
        conflicts: [],
        extractedData: {
          'sales_receipts': [serializer.serializeSaleReceipt(saleB)],
          'sale_items': [serializer.serializeSaleItem(saleItemB)],
          'stock_movements': [serializer.serializeStockMovement(mvB)],
        },
      );

      final mergeEngine = EntityMergeEngineImpl(db: db);
      final result = await mergeEngine.mergePackageData(preview, resolvingUserId: 'Admin');

      // Invariant 1: BOTH sales receipts must be preserved (customer transactions cannot be erased)
      expect(db.salesReceipts.containsKey('rcp_a_1'), isTrue);
      expect(db.salesReceipts.containsKey('rcp_b_1'), isTrue);
      expect(db.stockMovements.containsKey('sm_a_1'), isTrue);
      expect(db.stockMovements.containsKey('sm_b_1'), isTrue);

      // Invariant 2: A concurrent stock deficit conflict was quarantined
      expect(result.quarantinedConflictsCount, greaterThanOrEqualTo(1));
      final conflicts = db.syncConflicts.values.toList();
      expect(
        conflicts.any((c) => c.conflictType == 'concurrentStockDeficit' && c.entityId == 'book_concurrent_1'),
        isTrue,
        reason: 'Concurrent overselling must create a quarantined concurrentStockDeficit conflict',
      );
    });
  });

  group('Stage 08 — Sync Conflict Repository Tests', () {
    test('quarantines conflict and resolves with resolution actions', () async {
      final conflictRepo = SyncConflictRepositoryImpl(db: db);

      final conflict = SyncConflict(
        conflictId: 'conf_test_01',
        packageId: 'pkg_01',
        entityType: 'partners',
        entityId: 'partner_01',
        conflictType: SyncConflictType.duplicateSettlementAttempt,
        fairId: 'fair_01',
        sourceDeviceId: 'dev_peer',
        localValueJson: '{"name":"Local Name"}',
        incomingValueJson: '{"name":"Remote Name"}',
        status: SyncConflictStatus.quarantined,
        detectedAt: DateTime.now().toUtc(),
      );

      await db.syncConflicts.put(conflict.conflictId, SyncConflictModel.fromEntity(conflict));

      final quarantined = await conflictRepo.getConflicts(status: SyncConflictStatus.quarantined);
      expect(quarantined.length, equals(1));
      expect(quarantined.first.conflictId, equals('conf_test_01'));

      // Test Resolve Keep Local
      await conflictRepo.resolveConflict(
        conflictId: 'conf_test_01',
        resolution: SyncConflictStatus.resolvedKeepLocal,
        resolvingUserId: 'Partner_A',
        notes: 'Kept local after discussion',
      );

      final resolved = await conflictRepo.getConflict('conf_test_01');
      expect(resolved?.status, equals(SyncConflictStatus.resolvedKeepLocal));
      expect(resolved?.resolutionNotes, contains('Kept local'));
    });
  });

  group('Stage 08 — Complete 2-Device Workflow Simulation', () {
    test('Device A creates fair -> exports to Device B -> Device B transacts -> Device B exports incremental delta -> Device A imports without data loss', () async {
      final now = DateTime.now();

      // --- DEVICE A: INITIALIZATION ---
      final fair = BookFair(
        id: 'fair_workflow_1',
        name: 'International Kolkata Book Fair',
        location: 'Milan Mela Prangan',
        startDate: now,
        endDate: now.add(const Duration(days: 12)),
        estimatedBudgetPaise: 50000000,
        initialInvestmentPaise: 20000000,
        createdAt: now,
        updatedAt: now,
      );
      final partner = Partner(
        id: 'partner_wf_1',
        fairId: 'fair_workflow_1',
        fullName: 'Arjun Das',
        role: PartnerRole.owner,
        joinedAt: now,
        createdAt: now,
        updatedAt: now,
      );
      final book = Book(
        id: 'book_wf_1',
        fairId: 'fair_workflow_1',
        title: 'Devdas',
        author: 'Sarat Chandra Chattopadhyay',
        mrpPaise: 20000,
        defaultSellingPricePaise: 18000,
        openingStockQuantity: 50,
        createdAt: now,
        updatedAt: now,
      );
      final account = CashbookAccount(
        id: 'acc_wf_1',
        fairId: 'fair_workflow_1',
        accountName: 'Stall Cash Counter',
        accountType: 'cash',
        openingBalancePaise: 500000,
        currentBalancePaise: 500000,
        createdAt: now,
        updatedAt: now,
      );

      await db.bookFairs.put(fair.id, BookFairModel.fromEntity(fair));
      await db.partners.put(partner.id, PartnerModel.fromEntity(partner));
      await db.books.put(book.id, BookModel.fromEntity(book));
      await db.cashbookAccounts.put(account.id, CashbookAccountModel.fromEntity(account));

      final mvInit = StockMovement(
        id: 'sm_devdas_init',
        fairId: 'fair_workflow_1',
        bookId: 'book_wf_1',
        quantity: 50,
        movementType: StockMovementType.openingStock,
        movementDate: now,
        createdAt: now,
      );
      await db.stockMovements.put(mvInit.id, StockMovementModel.fromEntity(mvInit));

      // Device A exports the fair
      final exportServiceA = DataExchangeExportServiceImpl(db: db);
      final fairPackageZip = await exportServiceA.exportSelectedFair('fair_workflow_1');
      expect(fairPackageZip.isNotEmpty, isTrue);

      // --- DEVICE B: SEPARATE ENVIRONMENT SIMULATION ---
      final tempDirB = await Directory.systemTemp.createTemp('device_b_db_');
      try {
        await DatabaseInitializer.initTest(path: tempDirB.path);
        const dbB = AppDatabase();

        // Device B imports Device A's package
        final validatorB = ImportValidatorServiceImpl(db: dbB);
        final previewB = await validatorB.validateAndPreview(fairPackageZip);
        expect(previewB.isValid, isTrue);

        final mergeEngineB = EntityMergeEngineImpl(db: dbB);
        final importResultB = await mergeEngineB.mergePackageData(previewB, resolvingUserId: 'Counter_Volunteer');
        expect(importResultB.appliedRecordsCount, greaterThanOrEqualTo(3));

        // Verify Device B has fair, book, and account
        expect(dbB.bookFairs.containsKey('fair_workflow_1'), isTrue);
        expect(dbB.books.containsKey('book_wf_1'), isTrue);
        expect(dbB.cashbookAccounts.containsKey('acc_wf_1'), isTrue);

        // Device B performs operations at the sales counter:
        // Sells 2 copies of Devdas for ₹360 (36,000 paise)
        final saleB = SaleReceipt(
          id: 'rcp_b_counter',
          receiptNumber: 'RCP-B-001',
          fairId: 'fair_workflow_1',
          subtotalAmountPaise: 36000,
          totalAmountPaise: 36000,
          createdAt: now.add(const Duration(hours: 1)),
        );
        final itemB = SaleItem(
          id: 'si_b_counter',
          receiptId: 'rcp_b_counter',
          bookId: 'book_wf_1',
          bookTitle: 'Devdas',
          quantity: 2,
          unitMrpPaise: 20000,
          unitSellingPricePaise: 18000,
          lineTotalPaise: 36000,
          unitCostPaise: 10000,
          lineCogsPaise: 20000,
          lineGrossProfitPaise: 16000,
          createdAt: now.add(const Duration(hours: 1)),
        );
        final mvB = StockMovement(
          id: 'sm_b_counter',
          fairId: 'fair_workflow_1',
          bookId: 'book_wf_1',
          quantity: 2,
          movementType: StockMovementType.saleOut,
          referenceId: 'rcp_b_counter',
          movementDate: now.add(const Duration(hours: 1)),
          createdAt: now.add(const Duration(hours: 1)),
        );
        final txB = AccountTransaction(
          id: 'tx_b_counter',
          fairId: 'fair_workflow_1',
          accountId: 'acc_wf_1',
          transactionType: 'sale',
          direction: 'inflow',
          amountPaise: 36000,
          transactionDate: now.add(const Duration(hours: 1)),
          referenceType: 'sale',
          description: 'Sales receipt RCP-B-001',
          createdAt: now.add(const Duration(hours: 1)),
        );

        await dbB.salesReceipts.put(saleB.id, SaleReceiptModel.fromEntity(saleB));
        await dbB.saleItems.put(itemB.id, SaleItemModel.fromEntity(itemB));
        await dbB.stockMovements.put(mvB.id, StockMovementModel.fromEntity(mvB));
        await dbB.accountTransactions.put(txB.id, AccountTransactionModel.fromEntity(txB));

        // Track changes on Device B
        final changeTrackerB = SyncChangeTrackerImpl(db: dbB);
        await changeTrackerB.recordChange(
          entityType: 'sales_receipts',
          entityId: saleB.id,
          operationType: SyncOperationType.append,
          fairId: 'fair_workflow_1',
          payload: serializer.serializeSaleReceipt(saleB),
        );

        // Device B exports incremental delta update
        final exportServiceB = DataExchangeExportServiceImpl(
          db: dbB,
          deviceIdentityService: DeviceIdentityServiceImpl(db: dbB),
          changeTracker: changeTrackerB,
        );
        final deltaZip = await exportServiceB.exportIncrementalUpdate(
          fairId: 'fair_workflow_1',
          since: now.add(const Duration(minutes: 30)),
        );

        // --- BACK TO DEVICE A: MERGE DELTA ---
        await DatabaseInitializer.close();
        await DatabaseInitializer.initTest(path: TestDatabaseHelper.currentTempDir!.path);

        final validatorA = ImportValidatorServiceImpl(db: db);
        final previewDelta = await validatorA.validateAndPreview(deltaZip);
        expect(previewDelta.isValid, isTrue);

        final mergeEngineA = EntityMergeEngineImpl(db: db);
        final finalMerge = await mergeEngineA.mergePackageData(previewDelta, resolvingUserId: 'Admin');
        expect(finalMerge.appliedRecordsCount, greaterThanOrEqualTo(1));

        // Verify Device A now has Device B's sale and transactions!
        expect(db.salesReceipts.containsKey('rcp_b_counter'), isTrue);
        expect(db.saleItems.containsKey('si_b_counter'), isTrue);
        expect(db.stockMovements.containsKey('sm_b_counter'), isTrue);
        expect(db.accountTransactions.containsKey('tx_b_counter'), isTrue);

        // Cashbook balance reprojected with +₹360.00
        final accountA = db.cashbookAccounts.get('acc_wf_1')!;
        expect(accountA.currentBalancePaise, equals(500000 + 36000));
      } finally {
        await DatabaseInitializer.close();
        if (tempDirB.existsSync()) {
          try {
            await tempDirB.delete(recursive: true);
          } catch (_) {}
        }
        await TestDatabaseHelper.setUpSuiteDatabase();
      }
    });
  });
}
