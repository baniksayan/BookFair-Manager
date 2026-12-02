import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_constants.dart';
import '../../../book_fairs/domain/entities/book_fair.dart';
import '../../../book_fairs/domain/entities/investment.dart' as inv;
import '../../../book_fairs/domain/entities/partner.dart';
import '../../../cashbook/domain/entities/account_transaction.dart';
import '../../../cashbook/domain/entities/cashbook_account.dart';
import '../../../expenses/domain/entities/expense.dart';
import '../../../inventory/domain/entities/book.dart';
import '../../../inventory/domain/entities/purchase_batch.dart';
import '../../../inventory/domain/entities/purchase_item.dart';
import '../../../inventory/domain/entities/stock_movement.dart';
import '../../../inventory/domain/entities/supplier.dart';
import '../../../payments/domain/entities/payment_record.dart';
import '../../../sales/domain/entities/sale_item.dart';
import '../../../sales/domain/entities/sale_receipt.dart';
import '../../../settlement/domain/entities/daily_cash_reconciliation.dart';
import '../../../settlement/domain/entities/fair_closing_snapshot.dart';
import '../../../settlement/domain/entities/inventory_transfer.dart';
import '../../../settlement/domain/entities/partner_loan.dart';
import '../../../settlement/domain/entities/partner_settlement.dart';
import '../../../settlement/domain/entities/profit_sharing_agreement.dart';
import '../../data/models/exchange_package_log_model.dart';
import '../../domain/entities/exchange_package_log.dart';
import '../../domain/entities/sync_change.dart';
import '../../domain/models/exchange_manifest.dart';
import '../../domain/services/device_identity_service.dart';
import '../../domain/services/entity_json_serializer.dart';
import '../../domain/services/sync_change_tracker.dart';

abstract class DataExchangeExportService {
  Future<Uint8List> exportFullBackup();
  Future<Uint8List> exportSelectedFair(String fairId);
  Future<Uint8List> exportIncrementalUpdate({
    required String fairId,
    required DateTime since,
    String? parentPackageId,
  });
  Future<Uint8List> exportPartnerHandoff(String fairId);
}

class DataExchangeExportServiceImpl implements DataExchangeExportService {
  DataExchangeExportServiceImpl({
    AppDatabase? db,
    DeviceIdentityService? deviceIdentityService,
    SyncChangeTracker? changeTracker,
    EntityJsonSerializer? serializer,
    Uuid? uuid,
  })  : _db = db ?? const AppDatabase(),
        _deviceIdentityService =
            deviceIdentityService ?? DeviceIdentityServiceImpl(db: db),
        _changeTracker = changeTracker ?? SyncChangeTrackerImpl(db: db),
        _serializer = serializer ?? const EntityJsonSerializer(),
        _uuid = uuid ?? const Uuid();

  final AppDatabase _db;
  final DeviceIdentityService _deviceIdentityService;
  final SyncChangeTracker _changeTracker;
  final EntityJsonSerializer _serializer;
  final Uuid _uuid;

  @override
  Future<Uint8List> exportFullBackup() async {
    return _generatePackage(
      exportType: ExchangeExportType.fullBackup,
      fairIdFilter: null,
      sinceFilter: null,
    );
  }

  @override
  Future<Uint8List> exportSelectedFair(String fairId) async {
    return _generatePackage(
      exportType: ExchangeExportType.selectedFair,
      fairIdFilter: fairId,
      sinceFilter: null,
    );
  }

  @override
  Future<Uint8List> exportIncrementalUpdate({
    required String fairId,
    required DateTime since,
    String? parentPackageId,
  }) async {
    return _generatePackage(
      exportType: ExchangeExportType.incrementalUpdate,
      fairIdFilter: fairId,
      sinceFilter: since,
      parentPackageId: parentPackageId,
    );
  }

  @override
  Future<Uint8List> exportPartnerHandoff(String fairId) async {
    return _generatePackage(
      exportType: ExchangeExportType.partnerHandoff,
      fairIdFilter: fairId,
      sinceFilter: null,
    );
  }

  Future<Uint8List> _generatePackage({
    required ExchangeExportType exportType,
    String? fairIdFilter,
    DateTime? sinceFilter,
    String? parentPackageId,
  }) async {
    final identity = await _deviceIdentityService.getOrCreateDeviceIdentity();
    final packageId = 'pkg_${_uuid.v4()}';
    final now = DateTime.now().toUtc();

    final isFullBackup = exportType == ExchangeExportType.fullBackup;

    // 1. Gather filtered entity lists
    final fairs = _filterFairs(fairIdFilter, sinceFilter, isFullBackup);
    final fairIds = isFullBackup ? <String>{} : fairs.map((f) => f.id).toSet();
    if (!isFullBackup && fairIdFilter != null) fairIds.add(fairIdFilter);

    final partners = _filterPartners(fairIds, sinceFilter, isFullBackup);
    final investments = _filterInvestments(fairIds, sinceFilter, isFullBackup);
    final stockMovements = _filterStockMovements(fairIds, sinceFilter, isFullBackup);
    final referencedBatchIds = stockMovements
        .map((m) => m.referenceId)
        .whereType<String>()
        .toSet();
    final purchaseBatches = _filterBatches(
      fairIds,
      sinceFilter,
      isFullBackup,
      referencedBatchIds: referencedBatchIds,
    );
    final batchIds = purchaseBatches.map((b) => b.id).toSet();
    final purchaseItems = _filterPurchaseItems(batchIds, sinceFilter, isFullBackup);

    final salesReceipts = _filterReceipts(fairIds, sinceFilter, isFullBackup);
    final receiptIds = salesReceipts.map((r) => r.id).toSet();
    final saleItems = _filterSaleItems(receiptIds, sinceFilter, isFullBackup);

    // Referenced Books: all books in fair, purchase items, stock movements, sale items, or all if full backup
    final books = _filterBooks(
      fairIds,
      batchIds,
      receiptIds,
      sinceFilter,
      isFullBackup,
    );
    final suppliers = _filterSuppliers(purchaseBatches, isFullBackup);

    final expenses = _filterExpenses(fairIds, sinceFilter, isFullBackup);
    final expenseCategories = _db.expenseCategories.values.map((m) => m.toEntity()).toList();
    final cashbookAccounts = _filterAccounts(fairIds, sinceFilter, isFullBackup);
    final accountIds = cashbookAccounts.map((a) => a.id).toSet();
    final accountTransactions = _filterTransactions(fairIds, accountIds, sinceFilter, isFullBackup);
    final paymentRecords = _filterPayments(fairIds, sinceFilter, isFullBackup);

    final partnerLoans = _filterLoans(fairIds, sinceFilter, isFullBackup);
    final partnerSettlements = _filterSettlements(fairIds, sinceFilter, isFullBackup);
    final profitSharingAgreements = _filterAgreements(fairIds, sinceFilter, isFullBackup);
    final cashReconciliations = _filterCashReconciliations(fairIds, sinceFilter, isFullBackup);
    final inventoryTransfers = _filterTransfers(fairIds, sinceFilter, isFullBackup);
    final fairClosingSnapshots = _filterClosingSnapshots(fairIds, sinceFilter, isFullBackup);

    // 2. Prepare JSON data map
    final dataFiles = <String, List<dynamic>>{
      'data/book_fairs.json': fairs.map(_serializer.serializeBookFair).toList(),
      'data/partners.json': partners.map(_serializer.serializePartner).toList(),
      'data/investments.json': investments.map(_serializer.serializeInvestment).toList(),
      'data/books.json': books.map(_serializer.serializeBook).toList(),
      'data/suppliers.json': suppliers.map(_serializer.serializeSupplier).toList(),
      'data/purchase_batches.json': purchaseBatches.map(_serializer.serializePurchaseBatch).toList(),
      'data/purchase_items.json': purchaseItems.map(_serializer.serializePurchaseItem).toList(),
      'data/stock_movements.json': stockMovements.map(_serializer.serializeStockMovement).toList(),
      'data/expense_categories.json': expenseCategories.map(_serializer.serializeExpenseCategory).toList(),
      'data/expenses.json': expenses.map(_serializer.serializeExpense).toList(),
      'data/cashbook_accounts.json': cashbookAccounts.map(_serializer.serializeCashbookAccount).toList(),
      'data/account_transactions.json': accountTransactions.map(_serializer.serializeAccountTransaction).toList(),
      'data/payment_records.json': paymentRecords.map(_serializer.serializePaymentRecord).toList(),
      'data/sales_receipts.json': salesReceipts.map(_serializer.serializeSaleReceipt).toList(),
      'data/sale_items.json': saleItems.map(_serializer.serializeSaleItem).toList(),
      'data/partner_loans.json': partnerLoans.map(_serializer.serializePartnerLoan).toList(),
      'data/partner_settlements.json': partnerSettlements.map(_serializer.serializePartnerSettlement).toList(),
      'data/profit_sharing_agreements.json': profitSharingAgreements.map(_serializer.serializeProfitSharingAgreement).toList(),
      'data/cash_reconciliations.json': cashReconciliations.map(_serializer.serializeDailyCashReconciliation).toList(),
      'data/inventory_transfers.json': inventoryTransfers.map(_serializer.serializeInventoryTransfer).toList(),
      'data/fair_closing_snapshots.json': fairClosingSnapshots.map(_serializer.serializeFairClosingSnapshot).toList(),
    };

    final recordCounts = <String, int>{
      for (final entry in dataFiles.entries)
        entry.key.replaceFirst('data/', '').replaceFirst('.json', ''): entry.value.length,
    };

    // 3. Compute per-file checksums & build archive
    final archive = Archive();
    final fileChecksums = <String, String>{};

    for (final entry in dataFiles.entries) {
      final jsonBytes = utf8.encode(jsonEncode(entry.value));
      final hash = sha256.convert(jsonBytes).toString();
      fileChecksums[entry.key] = hash;
      archive.addFile(ArchiveFile(entry.key, jsonBytes.length, jsonBytes));
    }

    // 4. Metadata folder
    final exportMeta = {
      'exportType': exportType.name,
      'exportedAt': now.toIso8601String(),
      'fairIdFilter': fairIdFilter,
      'sinceFilter': sinceFilter?.toIso8601String(),
      'deviceId': identity.deviceId,
      'deviceName': identity.deviceName,
    };
    final exportMetaBytes = utf8.encode(jsonEncode(exportMeta));
    fileChecksums['metadata/export_info.json'] =
        sha256.convert(exportMetaBytes).toString();
    archive.addFile(ArchiveFile('metadata/export_info.json', exportMetaBytes.length, exportMetaBytes));

    // Changelog for incremental sync if applicable
    if (exportType == ExchangeExportType.incrementalUpdate) {
      final changes = await _changeTracker.getChanges(
        fairId: fairIdFilter,
        since: sinceFilter,
      );
      final changesJson = utf8.encode(jsonEncode(changes.map((c) => c.toJson()).toList()));
      fileChecksums['metadata/changes.json'] =
          sha256.convert(changesJson).toString();
      archive.addFile(ArchiveFile('metadata/changes.json', changesJson.length, changesJson));
    }

    // 5. Integrity folder
    final checksumsJson = utf8.encode(jsonEncode(fileChecksums));
    archive.addFile(ArchiveFile('integrity/checksums.json', checksumsJson.length, checksumsJson));

    // 6. Manifest
    final manifest = ExchangeManifest(
      packageId: packageId,
      packageFormatVersion: 1,
      sourceAppVersion: identity.appVersion,
      sourceSchemaVersion: DatabaseConstants.currentSchemaVersion,
      sourceDeviceId: identity.deviceId,
      sourceDeviceName: identity.deviceName,
      exportTimestampUtc: now,
      exportType: exportType,
      includedFairIds: fairIds.toList(),
      includedEntityTypes: recordCounts.keys.toList(),
      recordCounts: recordCounts,
      attachmentCount: 0,
      parentPackageId: parentPackageId,
      sinceTimestampUtc: sinceFilter,
      fileChecksums: fileChecksums,
    );

    final manifestBytes = utf8.encode(jsonEncode(manifest.toJson()));
    archive.addFile(ArchiveFile('manifest.json', manifestBytes.length, manifestBytes));

    // 7. Encode archive as ZIP
    final zipEncoder = ZipEncoder();
    final zipBytes = zipEncoder.encode(archive);
    if (zipBytes == null) {
      throw StateError('Failed to encode .bfmshare ZIP archive');
    }

    final finalBytes = Uint8List.fromList(zipBytes);
    final packageHash = sha256.convert(finalBytes).toString();

    // 8. Log package to audit history
    final log = ExchangePackageLog(
      packageId: packageId,
      direction: ExchangeDirection.export,
      exportType: exportType,
      fairId: fairIdFilter,
      sourceDeviceId: identity.deviceId,
      targetDeviceId: null,
      createdAt: now,
      sha256Checksum: packageHash,
      recordsCount: recordCounts.values.fold<int>(0, (sum, count) => sum + count),
      conflictsCount: 0,
      status: ExchangeLogStatus.generated,
      summaryJson: jsonEncode(recordCounts),
    );

    await _db.exchangePackageLogs.put(
      log.packageId,
      ExchangePackageLogModel.fromEntity(log),
    );
    await _db.exchangePackageLogs.flush();

    // 9. If incremental, mark unexported changes as exported
    if (exportType == ExchangeExportType.incrementalUpdate) {
      final unexported = await _changeTracker.getChanges(
        fairId: fairIdFilter,
        status: SyncChangeStatus.committed,
      );
      await _changeTracker.markChangesExported(unexported.map((c) => c.changeId).toList());
    }

    return finalBytes;
  }

  // --- Filtering Helpers ---

  List<BookFair> _filterFairs(String? fairId, DateTime? since, bool includeAll) {
    var list = _db.bookFairs.values.map((m) => m.toEntity()).toList();
    if (!includeAll && fairId != null) {
      list = list.where((f) => f.id == fairId).toList();
    }
    if (since != null) list = list.where((f) => f.updatedAt.isAfter(since)).toList();
    return list;
  }

  List<Partner> _filterPartners(Set<String> fairIds, DateTime? since, bool includeAll) {
    var list = _db.partners.values.map((m) => m.toEntity()).toList();
    if (!includeAll) {
      if (fairIds.isEmpty) return const [];
      list = list.where((p) => fairIds.contains(p.fairId)).toList();
    }
    if (since != null) list = list.where((p) => p.updatedAt.isAfter(since)).toList();
    return list;
  }

  List<inv.Investment> _filterInvestments(Set<String> fairIds, DateTime? since, bool includeAll) {
    var list = _db.investments.values.map((m) => m.toEntity()).toList();
    if (!includeAll) {
      if (fairIds.isEmpty) return const [];
      list = list.where((i) => fairIds.contains(i.fairId)).toList();
    }
    if (since != null) list = list.where((i) => i.updatedAt.isAfter(since)).toList();
    return list;
  }

  List<PurchaseBatch> _filterBatches(
    Set<String> fairIds,
    DateTime? since,
    bool includeAll, {
    Set<String> referencedBatchIds = const {},
  }) {
    var list = _db.purchaseBatches.values.map((m) => m.toEntity()).toList();
    if (!includeAll) {
      list = list
          .where(
            (b) =>
                fairIds.contains(b.fairId) || referencedBatchIds.contains(b.id),
          )
          .toList();
    }
    if (since != null) list = list.where((b) => b.createdAt.isAfter(since)).toList();
    return list;
  }

  List<PurchaseItem> _filterPurchaseItems(Set<String> batchIds, DateTime? since, bool includeAll) {
    var list = _db.purchaseItems.values.map((m) => m.toEntity()).toList();
    if (!includeAll) {
      if (batchIds.isEmpty) return const [];
      list = list.where((pi) => batchIds.contains(pi.batchId)).toList();
    }
    return list;
  }

  List<Book> _filterBooks(
    Set<String> fairIds,
    Set<String> batchIds,
    Set<String> receiptIds,
    DateTime? since,
    bool includeAll,
  ) {
    var all = _db.books.values.map((m) => m.toEntity()).toList();
    if (includeAll) {
      if (since != null) all = all.where((b) => b.updatedAt.isAfter(since)).toList();
      return all;
    }

    final referencedBookIds = <String>{};
    for (final b in all) {
      if (fairIds.contains(b.fairId)) referencedBookIds.add(b.id);
    }
    for (final pi in _db.purchaseItems.values) {
      if (batchIds.contains(pi.batchId)) referencedBookIds.add(pi.bookId);
    }
    for (final sm in _db.stockMovements.values) {
      if (fairIds.contains(sm.fairId)) referencedBookIds.add(sm.bookId);
    }
    for (final si in _db.saleItems.values) {
      if (receiptIds.contains(si.receiptId)) referencedBookIds.add(si.bookId);
    }

    var list = all.where((b) => referencedBookIds.contains(b.id)).toList();
    if (since != null) list = list.where((b) => b.updatedAt.isAfter(since)).toList();
    return list;
  }

  List<Supplier> _filterSuppliers(List<PurchaseBatch> batches, bool includeAll) {
    var all = _db.suppliers.values.map((m) => m.toEntity()).toList();
    if (includeAll) return all;
    final supplierIds = batches.map((b) => b.supplierId).whereType<String>().toSet();
    return all.where((s) => supplierIds.contains(s.id)).toList();
  }

  List<StockMovement> _filterStockMovements(Set<String> fairIds, DateTime? since, bool includeAll) {
    var list = _db.stockMovements.values.map((m) => m.toEntity()).toList();
    if (!includeAll) {
      if (fairIds.isEmpty) return const [];
      list = list.where((sm) => fairIds.contains(sm.fairId)).toList();
    }
    if (since != null) {
      list = list.where((sm) => sm.movementDate.isAfter(since) || sm.createdAt.isAfter(since)).toList();
    }
    return list;
  }

  List<Expense> _filterExpenses(Set<String> fairIds, DateTime? since, bool includeAll) {
    var list = _db.expenses.values.map((m) => m.toEntity()).toList();
    if (!includeAll) {
      if (fairIds.isEmpty) return const [];
      list = list.where((e) => fairIds.contains(e.fairId)).toList();
    }
    if (since != null) list = list.where((e) => e.updatedAt.isAfter(since)).toList();
    return list;
  }

  List<CashbookAccount> _filterAccounts(Set<String> fairIds, DateTime? since, bool includeAll) {
    var list = _db.cashbookAccounts.values.map((m) => m.toEntity()).toList();
    if (!includeAll) {
      if (fairIds.isEmpty) return const [];
      list = list.where((a) => fairIds.contains(a.fairId)).toList();
    }
    if (since != null) list = list.where((a) => a.updatedAt.isAfter(since)).toList();
    return list;
  }

  List<AccountTransaction> _filterTransactions(Set<String> fairIds, Set<String> accountIds, DateTime? since, bool includeAll) {
    var list = _db.accountTransactions.values.map((m) => m.toEntity()).toList();
    if (!includeAll) {
      if (fairIds.isEmpty) return const [];
      list = list.where((t) => fairIds.contains(t.fairId)).toList();
    }
    if (since != null) list = list.where((t) => t.transactionDate.isAfter(since) || t.createdAt.isAfter(since)).toList();
    return list;
  }

  List<PaymentRecord> _filterPayments(Set<String> fairIds, DateTime? since, bool includeAll) {
    var list = _db.paymentRecords.values.map((m) => m.toEntity()).toList();
    if (!includeAll) {
      if (fairIds.isEmpty) return const [];
      list = list.where((p) => fairIds.contains(p.fairId)).toList();
    }
    if (since != null) list = list.where((p) => p.paymentDate.isAfter(since) || p.createdAt.isAfter(since)).toList();
    return list;
  }

  List<SaleReceipt> _filterReceipts(Set<String> fairIds, DateTime? since, bool includeAll) {
    var list = _db.salesReceipts.values.map((m) => m.toEntity()).toList();
    if (!includeAll) {
      if (fairIds.isEmpty) return const [];
      list = list.where((r) => fairIds.contains(r.fairId)).toList();
    }
    if (since != null) list = list.where((r) => r.createdAt.isAfter(since)).toList();
    return list;
  }

  List<SaleItem> _filterSaleItems(Set<String> receiptIds, DateTime? since, bool includeAll) {
    var list = _db.saleItems.values.map((m) => m.toEntity()).toList();
    if (!includeAll) {
      if (receiptIds.isEmpty) return const [];
      list = list.where((si) => receiptIds.contains(si.receiptId)).toList();
    }
    if (since != null) list = list.where((si) => si.createdAt.isAfter(since)).toList();
    return list;
  }

  List<PartnerLoan> _filterLoans(Set<String> fairIds, DateTime? since, bool includeAll) {
    var list = _db.partnerLoans.values.map((m) => m.toEntity()).toList();
    if (!includeAll) {
      if (fairIds.isEmpty) return const [];
      list = list.where((l) => fairIds.contains(l.fairId)).toList();
    }
    if (since != null) list = list.where((l) => l.updatedAt.isAfter(since)).toList();
    return list;
  }

  List<PartnerSettlement> _filterSettlements(Set<String> fairIds, DateTime? since, bool includeAll) {
    var list = _db.partnerSettlements.values.map((m) => m.toEntity()).toList();
    if (!includeAll) {
      if (fairIds.isEmpty) return const [];
      list = list.where((s) => fairIds.contains(s.fairId)).toList();
    }
    if (since != null) list = list.where((s) => s.createdAt.isAfter(since)).toList();
    return list;
  }

  List<ProfitSharingAgreement> _filterAgreements(Set<String> fairIds, DateTime? since, bool includeAll) {
    var list = _db.profitSharingAgreements.values.map((m) => m.toEntity()).toList();
    if (!includeAll) {
      if (fairIds.isEmpty) return const [];
      list = list.where((a) => fairIds.contains(a.fairId)).toList();
    }
    if (since != null) list = list.where((a) => a.updatedAt.isAfter(since)).toList();
    return list;
  }

  List<DailyCashReconciliation> _filterCashReconciliations(Set<String> fairIds, DateTime? since, bool includeAll) {
    var list = _db.dailyCashReconciliations.values.map((m) => m.toEntity()).toList();
    if (!includeAll) {
      if (fairIds.isEmpty) return const [];
      list = list.where((d) => fairIds.contains(d.fairId)).toList();
    }
    if (since != null) list = list.where((d) => d.createdAt.isAfter(since)).toList();
    return list;
  }

  List<InventoryTransfer> _filterTransfers(Set<String> fairIds, DateTime? since, bool includeAll) {
    var list = _db.inventoryTransfers.values.map((m) => m.toEntity()).toList();
    if (!includeAll) {
      if (fairIds.isEmpty) return const [];
      list = list.where((t) => fairIds.contains(t.sourceFairId) || fairIds.contains(t.destinationFairId)).toList();
    }
    if (since != null) {
      list = list.where((t) => t.transferDate.isAfter(since) || t.createdAt.isAfter(since)).toList();
    }
    return list;
  }

  List<FairClosingSnapshot> _filterClosingSnapshots(Set<String> fairIds, DateTime? since, bool includeAll) {
    var list = _db.fairClosingSnapshots.values.map((m) => m.toEntity()).toList();
    if (!includeAll) {
      if (fairIds.isEmpty) return const [];
      list = list.where((s) => fairIds.contains(s.fairId)).toList();
    }
    if (since != null) list = list.where((s) => s.closedAt.isAfter(since)).toList();
    return list;
  }
}
