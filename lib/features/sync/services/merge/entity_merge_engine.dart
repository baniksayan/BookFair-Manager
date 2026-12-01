import 'dart:convert';
import 'package:uuid/uuid.dart';

import '../../../../core/database/app_database.dart';
import '../../../book_fairs/data/models/book_fair_model.dart';
import '../../../book_fairs/data/models/investment_model.dart';
import '../../../book_fairs/data/models/partner_model.dart';
import '../../../cashbook/data/models/account_transaction_model.dart';
import '../../../cashbook/data/models/cashbook_account_model.dart';
import '../../../expenses/data/models/expense_category_model.dart';
import '../../../expenses/data/models/expense_model.dart';
import '../../../inventory/data/models/book_model.dart';
import '../../../inventory/data/models/purchase_batch_model.dart';
import '../../../inventory/data/models/purchase_item_model.dart';
import '../../../inventory/data/models/stock_movement_model.dart';
import '../../../inventory/data/models/supplier_model.dart';
import '../../../inventory/domain/entities/stock_movement.dart';
import '../../../payments/data/models/payment_record_model.dart';
import '../../../sales/data/models/sale_item_model.dart';
import '../../../sales/data/models/sale_receipt_model.dart';
import '../../../settlement/data/models/daily_cash_reconciliation_model.dart';
import '../../../settlement/data/models/fair_closing_snapshot_model.dart';
import '../../../settlement/data/models/inventory_transfer_model.dart';
import '../../../settlement/data/models/partner_loan_model.dart';
import '../../../settlement/data/models/partner_settlement_model.dart';
import '../../../settlement/data/models/profit_sharing_agreement_model.dart';
import '../../data/models/exchange_package_log_model.dart';
import '../../data/models/sync_conflict_model.dart';
import '../../domain/entities/exchange_package_log.dart';
import '../../domain/entities/sync_conflict.dart';
import '../../domain/services/device_identity_service.dart';
import '../../domain/services/entity_json_serializer.dart';
import '../import/import_validator_service.dart';

class MergeResult {
  const MergeResult({
    required this.appliedRecordsCount,
    required this.skippedDuplicatesCount,
    required this.quarantinedConflictsCount,
    required this.quarantinedConflicts,
    required this.inventoryDeficitWarnings,
  });

  final int appliedRecordsCount;
  final int skippedDuplicatesCount;
  final int quarantinedConflictsCount;
  final List<SyncConflict> quarantinedConflicts;
  final List<String> inventoryDeficitWarnings;
}

abstract class EntityMergeEngine {
  Future<MergeResult> mergePackageData(
    ImportPreviewResult preview, {
    required String resolvingUserId,
  });
}

class EntityMergeEngineImpl implements EntityMergeEngine {
  EntityMergeEngineImpl({
    AppDatabase? db,
    EntityJsonSerializer? serializer,
    DeviceIdentityService? deviceIdentityService,
    Uuid? uuid,
  })  : _db = db ?? const AppDatabase(),
        _serializer = serializer ?? const EntityJsonSerializer(),
        _deviceIdentityService =
            deviceIdentityService ?? DeviceIdentityServiceImpl(db: db),
        _uuid = uuid ?? const Uuid();

  final AppDatabase _db;
  final EntityJsonSerializer _serializer;
  final DeviceIdentityService _deviceIdentityService;
  final Uuid _uuid;

  @override
  Future<MergeResult> mergePackageData(
    ImportPreviewResult preview, {
    required String resolvingUserId,
  }) async {
    if (!preview.isValid || preview.manifest == null) {
      throw ArgumentError('Cannot merge an invalid package preview.');
    }

    final manifest = preview.manifest!;
    final conflictsMap = {for (final c in preview.conflicts) c.entityId: c};
    final quarantined = <SyncConflict>[];

    // 1. Persist Quarantined Conflicts into Hive
    for (final conflict in preview.conflicts) {
      await _db.syncConflicts.put(
        conflict.conflictId,
        SyncConflictModel.fromEntity(conflict),
      );
      quarantined.add(conflict);
    }

    int appliedCount = 0;
    int skippedCount = 0;
    final extracted = preview.extractedData;

    // 2. Merge Fairs
    for (final json in extracted['book_fairs'] ?? <Map<String, dynamic>>[]) {
      final id = json['id'] as String;
      if (conflictsMap.containsKey(id)) continue;

      final incoming = _serializer.deserializeBookFair(json);
      final existing = _db.bookFairs.get(id);
      if (existing == null) {
        await _db.bookFairs.put(id, BookFairModel.fromEntity(incoming));
        appliedCount++;
      } else {
        if (incoming.updatedAt.millisecondsSinceEpoch > existing.toEntity().updatedAt.millisecondsSinceEpoch) {
          await _db.bookFairs.put(id, BookFairModel.fromEntity(incoming));
          appliedCount++;
        } else {
          skippedCount++;
        }
      }
    }

    // 3. Merge Partners
    for (final json in extracted['partners'] ?? <Map<String, dynamic>>[]) {
      final id = json['id'] as String;
      if (conflictsMap.containsKey(id)) continue;

      final incoming = _serializer.deserializePartner(json);
      final existing = _db.partners.get(id);
      if (existing == null) {
        await _db.partners.put(id, PartnerModel.fromEntity(incoming));
        appliedCount++;
      } else {
        if (incoming.updatedAt.millisecondsSinceEpoch > existing.toEntity().updatedAt.millisecondsSinceEpoch) {
          await _db.partners.put(id, PartnerModel.fromEntity(incoming));
          appliedCount++;
        } else {
          skippedCount++;
        }
      }
    }

    // 4. Merge Investments (Idempotent Append-Only)
    for (final json in extracted['investments'] ?? <Map<String, dynamic>>[]) {
      final id = json['id'] as String;
      if (conflictsMap.containsKey(id)) continue;

      if (!_db.investments.containsKey(id)) {
        final incoming = _serializer.deserializeInvestment(json);
        await _db.investments.put(id, InvestmentModel.fromEntity(incoming));
        appliedCount++;
      } else {
        skippedCount++;
      }
    }

    // 5. Merge Books (Metadata update only)
    for (final json in extracted['books'] ?? <Map<String, dynamic>>[]) {
      final id = json['id'] as String;
      if (conflictsMap.containsKey(id)) continue;

      final incoming = _serializer.deserializeBook(json);
      final existing = _db.books.get(id);
      if (existing == null) {
        await _db.books.put(id, BookModel.fromEntity(incoming));
        appliedCount++;
      } else {
        if (incoming.updatedAt.isAfter(existing.toEntity().updatedAt)) {
          await _db.books.put(id, BookModel.fromEntity(incoming));
          appliedCount++;
        } else {
          skippedCount++;
        }
      }
    }

    // 6. Merge Suppliers
    for (final json in extracted['suppliers'] ?? <Map<String, dynamic>>[]) {
      final id = json['id'] as String;
      if (conflictsMap.containsKey(id)) continue;

      final incoming = _serializer.deserializeSupplier(json);
      final existing = _db.suppliers.get(id);
      if (existing == null) {
        await _db.suppliers.put(id, SupplierModel.fromEntity(incoming));
        appliedCount++;
      } else {
        if (incoming.updatedAt.isAfter(existing.toEntity().updatedAt)) {
          await _db.suppliers.put(id, SupplierModel.fromEntity(incoming));
          appliedCount++;
        } else {
          skippedCount++;
        }
      }
    }

    // 7. Merge Purchase Batches & Items
    for (final json in extracted['purchase_batches'] ?? <Map<String, dynamic>>[]) {
      final id = json['id'] as String;
      if (conflictsMap.containsKey(id)) continue;

      if (!_db.purchaseBatches.containsKey(id)) {
        final incoming = _serializer.deserializePurchaseBatch(json);
        await _db.purchaseBatches.put(id, PurchaseBatchModel.fromEntity(incoming));
        appliedCount++;
      } else {
        skippedCount++;
      }
    }

    for (final json in extracted['purchase_items'] ?? <Map<String, dynamic>>[]) {
      final id = json['id'] as String;
      if (conflictsMap.containsKey(id)) continue;

      if (!_db.purchaseItems.containsKey(id)) {
        final incoming = _serializer.deserializePurchaseItem(json);
        await _db.purchaseItems.put(id, PurchaseItemModel.fromEntity(incoming));
        appliedCount++;
      } else {
        skippedCount++;
      }
    }

    // 8. Merge Stock Movements (Append-Only)
    for (final json in extracted['stock_movements'] ?? <Map<String, dynamic>>[]) {
      final id = json['id'] as String;
      if (conflictsMap.containsKey(id)) continue;

      if (!_db.stockMovements.containsKey(id)) {
        final incoming = _serializer.deserializeStockMovement(json);
        await _db.stockMovements.put(id, StockMovementModel.fromEntity(incoming));
        appliedCount++;
      } else {
        skippedCount++;
      }
    }

    // 9. Merge Expense Categories & Expenses
    for (final json in extracted['expense_categories'] ?? <Map<String, dynamic>>[]) {
      final id = json['id'] as String;
      if (!_db.expenseCategories.containsKey(id)) {
        final incoming = _serializer.deserializeExpenseCategory(json);
        await _db.expenseCategories.put(id, ExpenseCategoryModel.fromEntity(incoming));
        appliedCount++;
      }
    }

    for (final json in extracted['expenses'] ?? <Map<String, dynamic>>[]) {
      final id = json['id'] as String;
      if (conflictsMap.containsKey(id)) continue;

      if (!_db.expenses.containsKey(id)) {
        final incoming = _serializer.deserializeExpense(json);
        await _db.expenses.put(id, ExpenseModel.fromEntity(incoming));
        appliedCount++;
      } else {
        skippedCount++;
      }
    }

    // 10. Merge Cashbook Accounts (NEVER overwrite currentBalancePaise!)
    for (final json in extracted['cashbook_accounts'] ?? <Map<String, dynamic>>[]) {
      final id = json['id'] as String;
      if (conflictsMap.containsKey(id)) continue;

      final incoming = _serializer.deserializeCashbookAccount(json);
      final existing = _db.cashbookAccounts.get(id);
      if (existing == null) {
        await _db.cashbookAccounts.put(id, CashbookAccountModel.fromEntity(incoming));
        appliedCount++;
      } else {
        skippedCount++;
      }
    }

    // 11. Merge Account Transactions (Append-Only)
    for (final json in extracted['account_transactions'] ?? <Map<String, dynamic>>[]) {
      final id = json['id'] as String;
      if (conflictsMap.containsKey(id)) continue;

      if (!_db.accountTransactions.containsKey(id)) {
        final incoming = _serializer.deserializeAccountTransaction(json);
        await _db.accountTransactions.put(id, AccountTransactionModel.fromEntity(incoming));
        appliedCount++;
      } else {
        skippedCount++;
      }
    }

    // 12. Merge Payment Records (Append-Only)
    for (final json in extracted['payment_records'] ?? <Map<String, dynamic>>[]) {
      final id = json['id'] as String;
      if (conflictsMap.containsKey(id)) continue;

      if (!_db.paymentRecords.containsKey(id)) {
        final incoming = _serializer.deserializePaymentRecord(json);
        await _db.paymentRecords.put(id, PaymentRecordModel.fromEntity(incoming));
        appliedCount++;
      } else {
        skippedCount++;
      }
    }

    // 13. Merge Sales Receipts & Items (Append-Only)
    for (final json in extracted['sales_receipts'] ?? <Map<String, dynamic>>[]) {
      final id = json['id'] as String;
      if (conflictsMap.containsKey(id)) continue;

      if (!_db.salesReceipts.containsKey(id)) {
        final incoming = _serializer.deserializeSaleReceipt(json);
        await _db.salesReceipts.put(id, SaleReceiptModel.fromEntity(incoming));
        appliedCount++;
      } else {
        skippedCount++;
      }
    }

    for (final json in extracted['sale_items'] ?? <Map<String, dynamic>>[]) {
      final id = json['id'] as String;
      if (conflictsMap.containsKey(id)) continue;

      if (!_db.saleItems.containsKey(id)) {
        final incoming = _serializer.deserializeSaleItem(json);
        await _db.saleItems.put(id, SaleItemModel.fromEntity(incoming));
        appliedCount++;
      } else {
        skippedCount++;
      }
    }

    // 14. Merge Partner Loans & Settlements
    for (final json in extracted['partner_loans'] ?? <Map<String, dynamic>>[]) {
      final id = json['id'] as String;
      if (conflictsMap.containsKey(id)) continue;

      final incoming = _serializer.deserializePartnerLoan(json);
      final existing = _db.partnerLoans.get(id);
      if (existing == null) {
        await _db.partnerLoans.put(id, PartnerLoanModel.fromEntity(incoming));
        appliedCount++;
      } else {
        if (incoming.updatedAt.isAfter(existing.toEntity().updatedAt)) {
          await _db.partnerLoans.put(id, PartnerLoanModel.fromEntity(incoming));
          appliedCount++;
        } else {
          skippedCount++;
        }
      }
    }

    for (final json in extracted['partner_settlements'] ?? <Map<String, dynamic>>[]) {
      final id = json['id'] as String;
      if (conflictsMap.containsKey(id)) continue;

      if (!_db.partnerSettlements.containsKey(id)) {
        final incoming = _serializer.deserializePartnerSettlement(json);
        await _db.partnerSettlements.put(id, PartnerSettlementModel.fromEntity(incoming));
        appliedCount++;
      } else {
        skippedCount++;
      }
    }

    // 15. Merge Profit Sharing Agreements
    for (final json in extracted['profit_sharing_agreements'] ?? <Map<String, dynamic>>[]) {
      final id = json['id'] as String;
      if (conflictsMap.containsKey(id)) continue;

      final incoming = _serializer.deserializeProfitSharingAgreement(json);
      final existing = _db.profitSharingAgreements.get(id);
      if (existing == null) {
        await _db.profitSharingAgreements.put(id, ProfitSharingAgreementModel.fromEntity(incoming));
        appliedCount++;
      } else {
        if (incoming.updatedAt.isAfter(existing.toEntity().updatedAt)) {
          await _db.profitSharingAgreements.put(id, ProfitSharingAgreementModel.fromEntity(incoming));
          appliedCount++;
        } else {
          skippedCount++;
        }
      }
    }

    // 16. Merge Cash Reconciliations & Inventory Transfers
    for (final json in extracted['cash_reconciliations'] ?? <Map<String, dynamic>>[]) {
      final id = json['id'] as String;
      if (conflictsMap.containsKey(id)) continue;

      if (!_db.dailyCashReconciliations.containsKey(id)) {
        final incoming = _serializer.deserializeDailyCashReconciliation(json);
        await _db.dailyCashReconciliations.put(id, DailyCashReconciliationModel.fromEntity(incoming));
        appliedCount++;
      } else {
        skippedCount++;
      }
    }

    for (final json in extracted['inventory_transfers'] ?? <Map<String, dynamic>>[]) {
      final id = json['id'] as String;
      if (conflictsMap.containsKey(id)) continue;

      if (!_db.inventoryTransfers.containsKey(id)) {
        final incoming = _serializer.deserializeInventoryTransfer(json);
        await _db.inventoryTransfers.put(id, InventoryTransferModel.fromEntity(incoming));
        appliedCount++;
      } else {
        skippedCount++;
      }
    }

    // 17. Merge Fair Closing Snapshots (Immutable Audit Evidence)
    for (final json in extracted['fair_closing_snapshots'] ?? <Map<String, dynamic>>[]) {
      final id = json['id'] as String;
      if (conflictsMap.containsKey(id)) continue;

      if (!_db.fairClosingSnapshots.containsKey(id)) {
        final incoming = _serializer.deserializeFairClosingSnapshot(json);
        await _db.fairClosingSnapshots.put(id, FairClosingSnapshotModel.fromEntity(incoming));
        appliedCount++;
      } else {
        skippedCount++;
      }
    }

    // 18. CRITICAL REPROJECTION: Reproject Cashbook Balances from Ledger
    await _reprojectCashbookBalances();

    // 19. CRITICAL REPROJECTION: Reproject Inventory Stock Quantities from Stock Movements
    final stockReprojection = await _reprojectInventoryStock(manifest.packageId, manifest.sourceDeviceId);
    final warnings = stockReprojection.warnings;
    quarantined.addAll(stockReprojection.conflicts);

    // 20. Log Import completion into exchange package log
    final myIdentity = await _deviceIdentityService.getOrCreateDeviceIdentity();
    final log = ExchangePackageLog(
      packageId: manifest.packageId,
      direction: ExchangeDirection.import,
      exportType: manifest.exportType,
      fairId: manifest.includedFairIds.isNotEmpty ? manifest.includedFairIds.first : null,
      sourceDeviceId: manifest.sourceDeviceId,
      targetDeviceId: myIdentity.deviceId,
      createdAt: DateTime.now().toUtc(),
      sha256Checksum: preview.packageBytesLength.toString(),
      recordsCount: appliedCount,
      conflictsCount: quarantined.length,
      status: ExchangeLogStatus.applied,
      summaryJson: jsonEncode({
        'applied': appliedCount,
        'skipped': skippedCount,
        'conflicts': quarantined.length,
        'warnings': warnings.length,
        'resolvedBy': resolvingUserId,
      }),
    );

    await _db.exchangePackageLogs.put(
      log.packageId,
      ExchangePackageLogModel.fromEntity(log),
    );
    await _db.exchangePackageLogs.flush();

    return MergeResult(
      appliedRecordsCount: appliedCount,
      skippedDuplicatesCount: skippedCount,
      quarantinedConflictsCount: quarantined.length,
      quarantinedConflicts: quarantined,
      inventoryDeficitWarnings: warnings,
    );
  }

  /// Recalculates all cashbook account balances from the unified transaction ledger.
  /// Never accepts incoming balance numbers as authoritative source of truth.
  Future<void> _reprojectCashbookBalances() async {
    for (final accountModel in _db.cashbookAccounts.values) {
      final txs = _db.accountTransactions.values
          .where((t) => t.accountId == accountModel.id)
          .toList();

      int netDelta = 0;
      for (final t in txs) {
        final dir = t.direction.toLowerCase();
        if (dir == 'inflow' || dir == 'credit') {
          netDelta += t.amountPaise;
        } else if (dir == 'outflow' || dir == 'debit') {
          netDelta -= t.amountPaise;
        }
      }

      final calculatedBalance = accountModel.openingBalancePaise + netDelta;
      if (accountModel.currentBalancePaise != calculatedBalance) {
        final updated = CashbookAccountModel(
          id: accountModel.id,
          fairId: accountModel.fairId,
          accountName: accountModel.accountName,
          accountType: accountModel.accountType,
          openingBalancePaise: accountModel.openingBalancePaise,
          currentBalancePaise: calculatedBalance,
          isActive: accountModel.isActive,
          createdAtEpoch: accountModel.createdAtEpoch,
          updatedAtEpoch: DateTime.now().millisecondsSinceEpoch,
        );
        await _db.cashbookAccounts.put(accountModel.id, updated);
      }
    }
  }

  /// Recalculates book stock levels from all valid stock movements.
  /// Detects cross-device multi-counter concurrent sales that cause negative inventory.
  Future<({List<String> warnings, List<SyncConflict> conflicts})> _reprojectInventoryStock(
    String packageId,
    String sourceDeviceId,
  ) async {
    final warnings = <String>[];
    final stockConflicts = <SyncConflict>[];
    final movementsByBook = <String, List<StockMovementModel>>{};

    for (final m in _db.stockMovements.values) {
      movementsByBook.putIfAbsent(m.bookId, () => []).add(m);
    }

    for (final bookModel in _db.books.values) {
      final movements = movementsByBook[bookModel.id] ?? [];
      int netStock = 0;

      for (final m in movements) {
        final type = StockMovementType.fromString(m.movementType);
        if (type.isAddition) {
          netStock += m.quantity;
        } else if (m.movementType == 'manualAdjustment') {
          netStock += m.quantity;
        } else {
          netStock -= m.quantity;
        }
      }

      // If concurrent offline sales caused negative inventory, flag deficit conflict
      if (netStock < 0) {
        final warning =
            'Book "${bookModel.title}" (ID: ${bookModel.id}) has negative stock ($netStock copies) '
            'due to concurrent offline multi-counter sales. Physical count and manager audit required.';
        warnings.add(warning);

        final conflict = SyncConflict(
          conflictId: 'conf_stock_${_uuid.v4()}',
          packageId: packageId,
          entityType: 'books',
          entityId: bookModel.id,
          conflictType: SyncConflictType.concurrentStockDeficit,
          sourceDeviceId: sourceDeviceId,
          localValueJson: jsonEncode({'title': bookModel.title, 'calculatedStock': netStock}),
          incomingValueJson: jsonEncode({'deficit': netStock}),
          status: SyncConflictStatus.quarantined,
          detectedAt: DateTime.now().toUtc(),
          resolutionNotes: warning,
        );

        await _db.syncConflicts.put(
          conflict.conflictId,
          SyncConflictModel.fromEntity(conflict),
        );
        stockConflicts.add(conflict);
      }
    }

    return (warnings: warnings, conflicts: stockConflicts);
  }
}
