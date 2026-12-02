import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bookfair_manager/core/database/app_database.dart';
import 'package:bookfair_manager/core/utils/currency_formatter.dart';
import 'package:bookfair_manager/features/book_fairs/data/models/book_fair_model.dart';
import 'package:bookfair_manager/features/book_fairs/data/models/investment_model.dart';
import 'package:bookfair_manager/features/book_fairs/data/models/partner_model.dart';
import 'package:bookfair_manager/features/book_fairs/domain/entities/book_fair.dart';
import 'package:bookfair_manager/features/book_fairs/domain/entities/investment.dart';
import 'package:bookfair_manager/features/book_fairs/domain/entities/partner.dart';
import 'package:bookfair_manager/features/cashbook/domain/entities/cashbook_account.dart';
import 'package:bookfair_manager/features/expenses/domain/entities/expense.dart';
import 'package:bookfair_manager/features/inventory/data/models/book_model.dart';
import 'package:bookfair_manager/features/inventory/data/models/purchase_batch_model.dart';
import 'package:bookfair_manager/features/inventory/data/models/purchase_item_model.dart';
import 'package:bookfair_manager/features/inventory/data/models/stock_movement_model.dart';
import 'package:bookfair_manager/features/inventory/domain/entities/book.dart';
import 'package:bookfair_manager/features/inventory/domain/entities/purchase_batch.dart';
import 'package:bookfair_manager/features/inventory/domain/entities/purchase_item.dart';
import 'package:bookfair_manager/features/inventory/domain/entities/stock_movement.dart';
import 'package:bookfair_manager/features/payments/data/models/payment_record_model.dart';
import 'package:bookfair_manager/features/payments/domain/entities/payment_record.dart'
    hide PaymentMethod;
import 'package:bookfair_manager/features/reports/domain/services/report_data_aggregator.dart';
import 'package:bookfair_manager/features/reports/services/excel/excel_report_service.dart';
import 'package:bookfair_manager/features/reports/services/pdf/pdf_report_service.dart';
import 'package:bookfair_manager/features/sales/data/models/sale_item_model.dart';
import 'package:bookfair_manager/features/sales/data/models/sale_receipt_model.dart';
import 'package:bookfair_manager/features/sales/domain/entities/sale_item.dart';
import 'package:bookfair_manager/features/sales/domain/entities/sale_receipt.dart';
import 'package:bookfair_manager/features/settlement/data/datasources/settlement_local_datasource.dart';
import 'package:bookfair_manager/features/settlement/data/repositories/settlement_repository_impl.dart';
import 'package:bookfair_manager/features/sync/domain/entities/sync_conflict.dart';
import 'package:bookfair_manager/features/sync/domain/repositories/sync_conflict_repository.dart';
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
  final now = DateTime(2026, 11, 25, 10, 0);

  test(
    'DEF-003/DEF-020: CurrencyFormatter formats Indian numbering & fractional paise cleanly',
    () {
      expect(CurrencyFormatter.format(185000), equals('₹ 1,85,000'));
      expect(CurrencyFormatter.formatPaise(20930), equals('₹ 209.30'));
      expect(CurrencyFormatter.formatPaise(9070), equals('₹ 90.70'));
      expect(CurrencyFormatter.formatPaise(36000), equals('₹ 360'));
    },
  );

  test(
    'DEF-013: Entity value equality detects field edits for live Riverpod streams',
    () {
      final b1 = Book(
        id: 'b1',
        fairId: 'f1',
        title: 'Gora',
        author: 'Tagore',
        mrpPaise: 30000,
        defaultSellingPricePaise: 25000,
        condition: BookCondition.brandNew,
        openingStockQuantity: 5,
        createdAt: now,
        updatedAt: now,
      );
      final b2 = b1.copyWith(
        condition: BookCondition.good,
        openingStockQuantity: 10,
      );
      expect(b1 == b2, isFalse);

      final a1 = CashbookAccount(
        id: 'a1',
        fairId: 'f1',
        accountName: 'Cash',
        accountType: 'cash',
        openingBalancePaise: 10000,
        currentBalancePaise: 10000,
        createdAt: now,
        updatedAt: now,
      );
      final a2 = a1.copyWith(currentBalancePaise: 50000);
      expect(a1 == a2, isFalse);

      final e1 = Expense(
        id: 'e1',
        fairId: 'f1',
        categoryId: 'c1',
        title: 'Stall Banner',
        amountPaise: 50000,
        outstandingAmountPaise: 50000,
        expenseDate: now,
        createdAt: now,
        updatedAt: now,
      );
      final e2 = e1.copyWith(amountPaise: 75000);
      expect(e1 == e2, isFalse);
    },
  );

  test(
    'DEF-016: ContributionType.timeContribution persists cleanly in Hive model',
    () {
      final inv = Investment(
        id: 'inv_time_1',
        fairId: 'fair_1',
        partnerId: 'p1',
        amountPaise: 200000,
        contributionType: ContributionType.timeContribution,
        paymentMethod: PaymentMethod.other,
        contributionDate: now,
        notes: '8 hrs @ ₹250/hr',
        createdAt: now,
        updatedAt: now,
      );
      final model = InvestmentModel.fromEntity(inv);
      final roundTrip = model.toEntity();
      expect(
        roundTrip.contributionType,
        equals(ContributionType.timeContribution),
      );
      expect(roundTrip.notes, equals('8 hrs @ ₹250/hr'));
      expect(roundTrip.amountPaise, equals(200000));
    },
  );

  test(
    'DEF-004 & DEF-008: Weighted cost, purchase_batch payments, partner shares & 8-sheet Excel export',
    () async {
      final fair = BookFair(
        id: 'fair_rep_1',
        name: 'Siliguri Fair',
        location: 'Kanchenjunga Stadium',
        city: '',
        state: 'West Bengal',
        startDate: now,
        endDate: now.add(const Duration(days: 5)),
        closingDate: null,
        estimatedBudgetPaise: 10000000,
        initialInvestmentPaise: 5000000,
        createdAt: now,
        updatedAt: now,
      );
      await db.bookFairs.put(fair.id, BookFairModel.fromEntity(fair));

      final p1 = Partner(
        id: 'p1',
        fairId: fair.id,
        fullName: 'Aarav',
        role: PartnerRole.owner,
        profitSharingPercentage: 60.0,
        joinedAt: now,
        createdAt: now,
        updatedAt: now,
      );
      final p2 = Partner(
        id: 'p2',
        fairId: fair.id,
        fullName: 'Meera',
        role: PartnerRole.partner,
        profitSharingPercentage: 40.0,
        joinedAt: now,
        createdAt: now,
        updatedAt: now,
      );
      await db.partners.put(p1.id, PartnerModel.fromEntity(p1));
      await db.partners.put(p2.id, PartnerModel.fromEntity(p2));

      final book = Book(
        id: 'bk_1',
        fairId: fair.id,
        title: 'Pather Panchali',
        author: 'Bibhutibhushan',
        mrpPaise: 30000,
        defaultSellingPricePaise: 25000,
        estimatedCostPaise: 10000,
        createdAt: now,
        updatedAt: now,
      );
      await db.books.put(book.id, BookModel.fromEntity(book));

      final batch = PurchaseBatch(
        id: 'pb_1',
        fairId: fair.id,
        purchaseDate: now,
        invoiceNumber: 'INV-PB-001',
        totalQuantity: 10,
        totalBookCostPaise: 200000,
        totalAcquisitionCostPaise: 200000,
        paymentStatus: 'Partial',
        createdAt: now,
      );
      await db.purchaseBatches.put(
        batch.id,
        PurchaseBatchModel.fromEntity(batch),
      );

      final pItem = PurchaseItem(
        id: 'pi_1',
        batchId: batch.id,
        bookId: book.id,
        quantity: 10,
        unitPurchaseCostPaise: 20000,
        lineTotalPaise: 200000,
      );
      await db.purchaseItems.put(pItem.id, PurchaseItemModel.fromEntity(pItem));

      final stockIn = StockMovement(
        id: 'sm_1',
        fairId: fair.id,
        bookId: book.id,
        quantity: 10,
        movementType: StockMovementType.purchaseIn,
        referenceId: batch.id,
        movementDate: now,
        createdAt: now,
      );
      await db.stockMovements.put(
        stockIn.id,
        StockMovementModel.fromEntity(stockIn),
      );

      final pay = PaymentRecord(
        id: 'pay_1',
        fairId: fair.id,
        relatedEntityType: 'purchase_batch',
        relatedEntityId: batch.id,
        amountPaise: 120000,
        paymentMethod: 'cash',
        paymentDate: now,
        createdAt: now,
      );
      await db.paymentRecords.put(pay.id, PaymentRecordModel.fromEntity(pay));

      final sale = SaleReceipt(
        id: 'rcp_1',
        receiptNumber: 'R-001',
        fairId: fair.id,
        subtotalAmountPaise: 50000,
        totalAmountPaise: 50000,
        createdAt: now,
      );
      await db.salesReceipts.put(sale.id, SaleReceiptModel.fromEntity(sale));
      final sItem = SaleItem(
        id: 'si_1',
        receiptId: sale.id,
        bookId: book.id,
        bookTitle: book.title,
        quantity: 2,
        unitMrpPaise: 30000,
        unitSellingPricePaise: 25000,
        lineTotalPaise: 50000,
        unitCostPaise: 20000,
        lineCogsPaise: 40000,
        lineGrossProfitPaise: 10000,
        createdAt: now,
      );
      await db.saleItems.put(sItem.id, SaleItemModel.fromEntity(sItem));
      final stockOut = StockMovement(
        id: 'sm_2',
        fairId: fair.id,
        bookId: book.id,
        quantity: 2,
        movementType: StockMovementType.saleOut,
        referenceId: sale.id,
        movementDate: now,
        createdAt: now,
      );
      await db.stockMovements.put(
        stockOut.id,
        StockMovementModel.fromEntity(stockOut),
      );

      // Verify aggregator uses weighted purchase cost (₹200 * 8 = ₹1,600), not estimatedCost (₹100)
      const aggregator = ReportDataAggregator(db: db);
      final perf = await aggregator.aggregateFairPerformance(fair.id);
      expect(perf.remainingInventoryValuationPaise, equals(160000));
      expect(perf.isClosed, isFalse);

      final invVal = await aggregator.aggregateInventoryValuation(fair.id);
      expect(invVal.rows.single.unitCostPaise, equals(20000));
      expect(invVal.totalValuationPaise, equals(160000));

      // Verify purchase_batch payment type reduces outstanding balance properly
      final purchases = await aggregator.aggregatePurchaseSupplier(fair.id);
      expect(purchases.totalPaidPaise, equals(120000));
      expect(purchases.totalOutstandingPaise, equals(80000));

      // Verify partner configured 60/40 share instead of forced 50/50
      final settlement = await aggregator.aggregatePartnerSettlement(fair.id);
      final s1 = settlement.rows.firstWhere((r) => r.partnerId == 'p1');
      final s2 = settlement.rows.firstWhere((r) => r.partnerId == 'p2');
      expect(s1.sharePercentage, equals(60.0));
      expect(s2.sharePercentage, equals(40.0));

      final settlementRepo = SettlementRepositoryImpl(
        dataSource: SettlementLocalDataSourceImpl(db),
        db: db,
      );
      final agreement = await settlementRepo.getAgreementForFair(fair.id);
      expect(agreement?.partnerShares['p1'], equals(60.0));
      expect(agreement?.partnerShares['p2'], equals(40.0));

      // Verify Excel generates 8 sheets even when fair is open and formats City & State cleanly
      final dailySales = await aggregator.aggregateDailySales(fair.id);
      final expenses = await aggregator.aggregateExpenseLiability(fair.id);
      final cashRecon = await aggregator.aggregateDailyCashReconciliation(fair.id);
      final excelBytes =
          await const ExcelReportService().generateFairFinancialWorkbook(
            performance: perf,
            sales: dailySales,
            inventory: invVal,
            purchases: purchases,
            expenses: expenses,
            cashReconciliation: cashRecon,
            settlements: settlement,
          );
      final decodedExcel = Excel.decodeBytes(excelBytes);
      expect(decodedExcel.tables.containsKey('Fair Closing'), isTrue);
      expect(decodedExcel.tables.length, equals(8));
      final cityStateRow = decodedExcel.tables['Fair Overview']!.rows.firstWhere(
        (r) => r.isNotEmpty && r[0]?.value?.toString() == 'City & State',
      );
      expect(cityStateRow[1]?.value?.toString(), equals('West Bengal'));

      // Verify PDF builds cleanly with Roboto TTF font supporting Rupee glyph
      final pdfBytes =
          await const PdfReportService().generateFairPerformancePdf(perf);
      expect(pdfBytes.length, greaterThan(1000));
    },
  );

  test(
    'DEF-009: Full backup includes global batches & edited fair detects conflict on re-import',
    () async {
      final fair = BookFair(
        id: 'fair_sync_def009',
        name: 'Kolkata Book Fair',
        location: 'Central Park',
        startDate: now,
        endDate: now.add(const Duration(days: 7)),
        estimatedBudgetPaise: 5000000,
        initialInvestmentPaise: 2000000,
        createdAt: now,
        updatedAt: now,
      );
      await db.bookFairs.put(fair.id, BookFairModel.fromEntity(fair));

      final globalBatch = PurchaseBatch(
        id: 'pb_global_1',
        fairId: 'global',
        purchaseDate: now,
        invoiceNumber: 'INV-GLB-01',
        totalQuantity: 5,
        totalBookCostPaise: 100000,
        totalAcquisitionCostPaise: 100000,
        paymentStatus: 'Pending',
        createdAt: now,
      );
      await db.purchaseBatches.put(
        globalBatch.id,
        PurchaseBatchModel.fromEntity(globalBatch),
      );

      final exporter = DataExchangeExportServiceImpl(db: db);
      final fullZipBytes = await exporter.exportFullBackup();

      // Inspect archive directly: must contain pb_global_1!
      final archive = ZipDecoder().decodeBytes(fullZipBytes);
      final batchesEntry = archive.findFile('data/purchase_batches.json')!;
      final batchesJson =
          jsonDecode(utf8.decode(batchesEntry.content as List<int>)) as List;
      expect(batchesJson.any((b) => b['id'] == 'pb_global_1'), isTrue);

      // Edit local fair budget & re-import previously exported package -> must detect conflict!
      final editedFair = fair.copyWith(
        estimatedBudgetPaise: 7500000,
        updatedAt: now.add(const Duration(minutes: 5)),
      );
      await db.bookFairs.put(editedFair.id, BookFairModel.fromEntity(editedFair));

      final validator = ImportValidatorServiceImpl(db: db);
      final preview = await validator.validateAndPreview(fullZipBytes);
      expect(preview.isValid, isTrue);
      expect(preview.conflictingRecordsCount, equals(1));
      expect(preview.conflicts.single.entityType, equals('book_fairs'));
      expect(
        preview.conflicts.single.conflictType,
        equals(SyncConflictType.mutableConcurrentEdit),
      );

      final mergeEngine = EntityMergeEngineImpl(db: db);
      final mergeResult = await mergeEngine.mergePackageData(
        preview,
        resolvingUserId: 'Manager',
      );
      expect(mergeResult.quarantinedConflictsCount, equals(1));
      expect(db.bookFairs.get(fair.id)!.estimatedBudgetPaise, equals(7500000));

      // Resolving with resolvedAcceptIncoming applies incoming value (₹50,000)
      final conflictRepo = SyncConflictRepositoryImpl(db: db);
      await conflictRepo.resolveConflict(
        conflictId: preview.conflicts.single.conflictId,
        resolution: SyncConflictStatus.resolvedAcceptIncoming,
        resolvingUserId: 'Manager',
        notes: 'Accept backup value',
      );
      expect(db.bookFairs.get(fair.id)!.estimatedBudgetPaise, equals(5000000));
    },
  );
}
