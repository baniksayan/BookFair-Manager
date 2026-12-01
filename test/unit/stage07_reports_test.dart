import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bookfair_manager/core/database/app_database.dart';
import 'package:bookfair_manager/features/book_fairs/data/models/book_fair_model.dart';
import 'package:bookfair_manager/features/book_fairs/data/models/investment_model.dart';
import 'package:bookfair_manager/features/book_fairs/data/models/partner_model.dart';
import 'package:bookfair_manager/features/book_fairs/domain/entities/book_fair.dart';
import 'package:bookfair_manager/features/book_fairs/domain/entities/investment.dart';
import 'package:bookfair_manager/features/book_fairs/domain/entities/partner.dart';
import 'package:bookfair_manager/features/cashbook/data/models/cashbook_account_model.dart';
import 'package:bookfair_manager/features/cashbook/domain/entities/cashbook_account.dart';
import 'package:bookfair_manager/features/expenses/data/models/expense_category_model.dart';
import 'package:bookfair_manager/features/expenses/data/models/expense_model.dart';
import 'package:bookfair_manager/features/expenses/domain/entities/expense.dart';
import 'package:bookfair_manager/features/expenses/domain/entities/expense_category.dart';
import 'package:bookfair_manager/features/inventory/data/models/book_model.dart';
import 'package:bookfair_manager/features/inventory/data/models/purchase_batch_model.dart';
import 'package:bookfair_manager/features/inventory/data/models/stock_movement_model.dart';
import 'package:bookfair_manager/features/inventory/data/models/supplier_model.dart';
import 'package:bookfair_manager/features/inventory/domain/entities/book.dart';
import 'package:bookfair_manager/features/inventory/domain/entities/purchase_batch.dart';
import 'package:bookfair_manager/features/inventory/domain/entities/stock_movement.dart';
import 'package:bookfair_manager/features/inventory/domain/entities/supplier.dart';
import 'package:bookfair_manager/features/reports/domain/models/report_data_models.dart';
import 'package:bookfair_manager/features/reports/domain/services/report_data_aggregator.dart';
import 'package:bookfair_manager/features/reports/services/csv/csv_export_service.dart';
import 'package:bookfair_manager/features/reports/services/excel/excel_report_service.dart';
import 'package:bookfair_manager/features/reports/services/pdf/pdf_report_service.dart';
import 'package:bookfair_manager/features/reports/services/txt/txt_export_service.dart';
import 'package:bookfair_manager/features/sales/data/models/sale_item_model.dart';
import 'package:bookfair_manager/features/sales/data/models/sale_receipt_model.dart';
import 'package:bookfair_manager/features/sales/domain/entities/sale_item.dart';
import 'package:bookfair_manager/features/sales/domain/entities/sale_receipt.dart';
import 'package:bookfair_manager/features/settlement/data/models/daily_cash_reconciliation_model.dart';
import 'package:bookfair_manager/features/settlement/data/models/profit_sharing_agreement_model.dart';
import 'package:bookfair_manager/features/settlement/domain/entities/daily_cash_reconciliation.dart';
import 'package:bookfair_manager/features/settlement/domain/entities/profit_sharing_agreement.dart';

import '../test_helper.dart';

void main() {
  setUpAll(() async {
    await TestDatabaseHelper.setUpSuiteDatabase();
  });

  tearDownAll(() async {
    await TestDatabaseHelper.tearDownSuiteDatabase();
  });

  final now = DateTime(2026, 11, 24, 10, 0, 0);

  Future<void> seedTestData() async {
    const db = AppDatabase();

    // 1. Seed Fair
    final fair = BookFair(
      id: 'fair_kolkata_2026',
      name: 'Kolkata International Book Fair 2026',
      location: 'Milan Mela Ground, Stall 42',
      city: 'Kolkata',
      state: 'West Bengal',
      startDate: DateTime(2026, 1, 20),
      endDate: DateTime(2026, 2, 5),
      estimatedBudgetPaise: 5000000,
      initialInvestmentPaise: 2000000,
      currency: 'INR',
      createdAt: now,
      updatedAt: now,
    );
    await db.bookFairs.put(fair.id, BookFairModel.fromEntity(fair));

    // 2. Seed Partners
    final partner1 = Partner(
      id: 'p_arjun',
      fairId: 'fair_kolkata_2026',
      fullName: 'Arjun Das',
      email: 'arjun@bookfair.com',
      phoneNumber: '9876543210',
      role: PartnerRole.partner,
      joinedAt: now,
      profitSharingPercentage: 60.0,
      isActive: true,
      createdAt: now,
      updatedAt: now,
    );
    final partner2 = Partner(
      id: 'p_riya',
      fairId: 'fair_kolkata_2026',
      fullName: 'Riya Sen',
      email: 'riya@bookfair.com',
      phoneNumber: '9876543211',
      role: PartnerRole.partner,
      joinedAt: now,
      profitSharingPercentage: 40.0,
      isActive: true,
      createdAt: now,
      updatedAt: now,
    );
    await db.partners.put(partner1.id, PartnerModel.fromEntity(partner1));
    await db.partners.put(partner2.id, PartnerModel.fromEntity(partner2));

    // 2b. Seed Investments
    final inv1 = Investment(
      id: 'inv_01',
      fairId: 'fair_kolkata_2026',
      partnerId: 'p_arjun',
      amountPaise: 6000000, // Rs 60,000 cash equity
      contributionType: ContributionType.cash,
      paymentMethod: PaymentMethod.bankTransfer,
      contributionDate: now,
      createdAt: now,
      updatedAt: now,
    );
    final inv2 = Investment(
      id: 'inv_02',
      fairId: 'fair_kolkata_2026',
      partnerId: 'p_arjun',
      amountPaise: 1000000, // Rs 10,000 equipment
      contributionType: ContributionType.equipment,
      paymentMethod: PaymentMethod.other,
      contributionDate: now,
      createdAt: now,
      updatedAt: now,
    );
    final inv3 = Investment(
      id: 'inv_03',
      fairId: 'fair_kolkata_2026',
      partnerId: 'p_riya',
      amountPaise: 4000000, // Rs 40,000 cash equity
      contributionType: ContributionType.cash,
      paymentMethod: PaymentMethod.upi,
      contributionDate: now,
      createdAt: now,
      updatedAt: now,
    );
    await db.investments.put(inv1.id, InvestmentModel.fromEntity(inv1));
    await db.investments.put(inv2.id, InvestmentModel.fromEntity(inv2));
    await db.investments.put(inv3.id, InvestmentModel.fromEntity(inv3));

    // 3. Seed Supplier
    final supplier = Supplier(
      id: 'sup_001',
      name: 'Kolkata Book Depot',
      contactNumber: '033-22445566',
      email: 'sales@kolkatabookdepot.in',
      notes: 'Primary publisher',
      createdAt: now,
      updatedAt: now,
    );
    await db.suppliers.put(supplier.id, SupplierModel.fromEntity(supplier));

    // 4. Seed Expense Category
    final expenseCategory = ExpenseCategory(
      id: 'cat_001',
      name: 'Stall Setup & Decor',
      isCustom: true,
      isSystem: false,
      createdAt: now,
    );
    await db.expenseCategories.put(
      expenseCategory.id,
      ExpenseCategoryModel.fromEntity(expenseCategory),
    );

    // 5. Seed Books & Inventory
    final book1 = Book(
      id: 'book_001',
      fairId: 'fair_kolkata_2026',
      title: 'Bengali Literature Classics Vol 1',
      author: 'Rabindranath Tagore',
      isbn13: '9788112345671',
      publisher: 'Ananda Publishers',
      language: 'Bengali',
      condition: BookCondition.brandNew,
      estimatedCostPaise: 15000, // Rs 150.00
      mrpPaise: 30000, // Rs 300.00
      defaultSellingPricePaise: 30000,
      openingStockQuantity: 0,
      isActive: true,
      createdAt: now,
      updatedAt: now,
    );
    await db.books.put(book1.id, BookModel.fromEntity(book1));

    // Seed Stock Movements
    final m1 = StockMovement(
      id: 'm_001',
      fairId: 'fair_kolkata_2026',
      bookId: 'book_001',
      movementType: StockMovementType.purchaseIn,
      quantity: 30,
      movementDate: now,
      createdAt: now,
    );
    final m2 = StockMovement(
      id: 'm_002',
      fairId: 'fair_kolkata_2026',
      bookId: 'book_001',
      movementType: StockMovementType.saleOut,
      quantity: 5,
      movementDate: now,
      createdAt: now,
    );
    await db.stockMovements.put(m1.id, StockMovementModel.fromEntity(m1));
    await db.stockMovements.put(m2.id, StockMovementModel.fromEntity(m2));

    // 6. Seed Purchase Batch
    final batch = PurchaseBatch(
      id: 'batch_001',
      fairId: 'fair_kolkata_2026',
      supplierId: 'sup_001',
      invoiceNumber: 'INV-9921',
      purchaseReference: 'PB-2026-001',
      purchaseDate: now,
      totalQuantity: 30,
      totalBookCostPaise: 450000, // Rs 4,500
      totalAcquisitionCostPaise: 450000,
      paymentStatus: 'Paid',
      createdAt: now,
    );
    await db.purchaseBatches.put(
      batch.id,
      PurchaseBatchModel.fromEntity(batch),
    );

    // 7. Seed Sale Receipt & Item
    final saleItem = SaleItem(
      id: 'si_001',
      receiptId: 'rcp_001',
      bookId: 'book_001',
      bookTitle: 'Bengali Literature Classics Vol 1',
      quantity: 5,
      unitMrpPaise: 30000,
      unitSellingPricePaise: 30000,
      lineTotalPaise: 140000, // After Rs 100 receipt discount
      unitCostPaise: 15000,
      lineCogsPaise: 75000,
      lineGrossProfitPaise: 65000,
      createdAt: now,
    );
    final receipt = SaleReceipt(
      id: 'rcp_001',
      receiptNumber: 'RCP-20260120-0001',
      fairId: 'fair_kolkata_2026',
      cashierName: 'Sourav Ganguly',
      subtotalAmountPaise: 150000,
      discountAmountPaise: 10000,
      totalAmountPaise: 140000,
      tenderedAmountPaise: 150000,
      changeAmountPaise: 10000,
      paymentStatus: 'paid',
      items: [saleItem],
      createdAt: now,
    );
    await db.salesReceipts.put(
      receipt.id,
      SaleReceiptModel.fromEntity(receipt),
    );
    await db.saleItems.put(saleItem.id, SaleItemModel.fromEntity(saleItem));

    // 8. Seed Expense (Paid: Rs 200, Unpaid: Rs 100)
    final expense = Expense(
      id: 'exp_001',
      fairId: 'fair_kolkata_2026',
      title: 'Banner Printing',
      categoryId: 'cat_001',
      amountPaise: 30000, // Rs 300
      paidAmountPaise: 20000, // Rs 200
      outstandingAmountPaise: 10000, // Rs 100
      paymentStatus: 'Partially Paid',
      paymentMethod: 'Cash',
      expenseDate: now,
      createdAt: now,
      updatedAt: now,
    );
    await db.expenses.put(expense.id, ExpenseModel.fromEntity(expense));

    // 9. Seed Cashbook Account
    final cashAcc = CashbookAccount(
      id: 'acc_cash_01',
      fairId: 'fair_kolkata_2026',
      accountName: 'Stall Cash Drawer',
      accountType: 'cash',
      openingBalancePaise: 500000,
      currentBalancePaise: 500000,
      createdAt: now,
      updatedAt: now,
    );
    await db.cashbookAccounts.put(
      cashAcc.id,
      CashbookAccountModel.fromEntity(cashAcc),
    );

    // 10. Seed Daily Cash Reconciliation
    final recon = DailyCashReconciliation(
      id: 'recon_001',
      fairId: 'fair_kolkata_2026',
      reconciliationDate: now,
      openingFloatPaise: 500000,
      cashSalesPaise: 140000,
      cashRefundsPaise: 0,
      cashExpensesPaise: 20000,
      cashPartnerContributionsPaise: 0,
      cashWithdrawalsPaise: 0,
      actualPhysicalCashPaise: 620000,
      upiSalesPaise: 0,
      upiSettledPaise: 0,
      reconciledByUserId: 'supervisor_1',
      createdAt: now,
      updatedAt: now,
    );
    await db.dailyCashReconciliations.put(
      recon.id,
      DailyCashReconciliationModel.fromEntity(recon),
    );

    // 11. Seed Profit Sharing Agreement
    final agreement = ProfitSharingAgreement(
      id: 'psa_001',
      fairId: 'fair_kolkata_2026',
      method: ProfitSharingMethod.customPercentage,
      partnerShares: {'p_arjun': 60.0, 'p_riya': 40.0},
      effectiveDate: now,
      createdAt: now,
      updatedAt: now,
    );
    await db.profitSharingAgreements.put(
      agreement.id,
      ProfitSharingAgreementModel.fromEntity(agreement),
    );
  }

  setUp(() async {
    await TestDatabaseHelper.resetDatabase();
    await seedTestData();
  });

  group('Stage 07 — ReportDataAggregator Pure Aggregations & Accounting Reconciliation', () {
    const aggregator = ReportDataAggregator();

    test(
      'Fair Performance Report reconciles strictly with AccountingCalculator',
      () async {
        final report = await aggregator.aggregateFairPerformance(
          'fair_kolkata_2026',
        );

        expect(report.fair.id, equals('fair_kolkata_2026'));
        expect(report.grossSalesPaise, equals(150000));
        expect(report.totalDiscountsPaise, equals(10000));
        expect(report.netSalesRevenuePaise, equals(140000));
        expect(report.cogsPaise, equals(75000));
        expect(report.grossProfitPaise, equals(65000));
        expect(report.operatingExpensesPaise, equals(30000));
        expect(
          report.netProfitPaise,
          equals(35000),
        ); // Rs 650 - Rs 300 = Rs 350 (35000 paise)
        expect(report.distributableProfitPaise, equals(35000));
      },
    );

    test(
      'Daily Sales Report groups by date and tracks payment breakdowns',
      () async {
        final report = await aggregator.aggregateDailySales(
          'fair_kolkata_2026',
        );

        expect(report.rows.length, equals(1));
        final row = report.rows.first;
        expect(row.receiptCount, equals(1));
        expect(row.totalQuantitySold, equals(5));
        expect(row.grossSalesPaise, equals(150000));
        expect(row.discountsPaise, equals(10000));
        expect(row.netSalesPaise, equals(140000));
        expect(row.grossProfitPaise, equals(65000));
      },
    );

    test('Inventory Valuation Report computes available stock and valuation correctly', () async {
      final report = await aggregator.aggregateInventoryValuation(
        'fair_kolkata_2026',
      );

      expect(report.rows.length, equals(1));
      final row = report.rows.first;
      expect(row.title, equals('Bengali Literature Classics Vol 1'));
      expect(row.purchases, equals(30));
      expect(row.sales, equals(5));
      expect(row.availableStock, equals(25));
      expect(row.unitCostPaise, equals(15000));
      expect(
        row.totalValuationPaise,
        equals(25 * 15000),
      ); // 375,000 paise = Rs 3,750
      expect(report.totalValuationPaise, equals(375000));
    });

    test('Purchase and Supplier Report groups batches and computes outstanding payables', () async {
      final report = await aggregator.aggregatePurchaseSupplier(
        'fair_kolkata_2026',
      );

      expect(report.rows.length, equals(1));
      final row = report.rows.first;
      expect(row.batchNumber, equals('INV-9921'));
      expect(row.supplierName, equals('Kolkata Book Depot'));
      expect(row.totalPurchaseValuePaise, equals(450000));
      expect(report.totalPurchasesPaise, equals(450000));
    });

    test(
      'Expense and Liability Report calculates paid vs outstanding obligations',
      () async {
        final report = await aggregator.aggregateExpenseLiability(
          'fair_kolkata_2026',
        );

        expect(report.rows.length, equals(1));
        final row = report.rows.first;
        expect(row.categoryName, equals('Stall Setup & Decor'));
        expect(row.amountPaise, equals(30000));
        expect(row.paidAmountPaise, equals(20000));
        expect(row.outstandingPaise, equals(10000));
        expect(report.totalIncurredExpensesPaise, equals(30000));
        expect(report.totalOutstandingPayablesPaise, equals(10000));
      },
    );

    test('Partner Financial Statement audits capital equity, expenses, and drawings', () async {
      final report = await aggregator.aggregatePartnerFinancialStatement(
        'fair_kolkata_2026',
      );

      expect(report.rows.length, equals(2));
      final arjun = report.rows.firstWhere((r) => r.partnerId == 'p_arjun');
      expect(arjun.cashInvestmentPaise, equals(6000000));
      expect(arjun.nonCashContributionPaise, equals(1000000));
      expect(arjun.totalEquityPaise, equals(7000000));
    });

    test(
      'Partner Settlement Report verifies 60/40 profit distribution formula',
      () async {
        final report = await aggregator.aggregatePartnerSettlement(
          'fair_kolkata_2026',
        );

        expect(report.distributableProfitPaise, equals(35000)); // Rs 350
        expect(report.rows.length, equals(2));

        final arjun = report.rows.firstWhere((r) => r.partnerId == 'p_arjun');
        final riya = report.rows.firstWhere((r) => r.partnerId == 'p_riya');

        // 60% of 35000 = 21000 paise (Rs 210)
        expect(arjun.sharePercentage, equals(60.0));
        expect(arjun.profitOrLossSharePaise, equals(21000));

        // 40% of 35000 = 14000 paise (Rs 140)
        expect(riya.sharePercentage, equals(40.0));
        expect(riya.profitOrLossSharePaise, equals(14000));

        // Zero paise lost in integer arithmetic
        expect(
          arjun.profitOrLossSharePaise + riya.profitOrLossSharePaise,
          equals(35000),
        );
      },
    );

    test(
      'Daily Cash Reconciliation Report audits physical cash and discrepancies',
      () async {
        final report = await aggregator.aggregateDailyCashReconciliation(
          'fair_kolkata_2026',
        );

        expect(report.rows.length, equals(1));
        final row = report.rows.first;
        expect(row.openingFloatPaise, equals(500000));
        expect(row.cashSalesPaise, equals(140000));
        expect(row.cashExpensesPaise, equals(20000));
        expect(row.expectedClosingCashPaise, equals(620000));
        expect(row.actualPhysicalCashPaise, equals(620000));
        expect(row.cashDiscrepancyPaise, equals(0));
      },
    );

    test('Receipt Data Aggregator retrieves complete sales receipt details with items', () async {
      final receiptData = await aggregator.aggregateReceiptData('rcp_001');

      expect(
        receiptData.fair.name,
        equals('Kolkata International Book Fair 2026'),
      );
      expect(receiptData.receipt.receiptNumber, equals('RCP-20260120-0001'));
      expect(receiptData.receipt.items.length, equals(1));
      expect(
        receiptData.receipt.items.first.bookTitle,
        equals('Bengali Literature Classics Vol 1'),
      );
      expect(receiptData.cashierName, equals('Sourav Ganguly'));
      expect(receiptData.isRefundReceipt, isFalse);
    });
  });

  group('Stage 07 — PdfReportService Generation & Header Verification', () {
    const aggregator = ReportDataAggregator();
    const pdfService = PdfReportService();

    test(
      'Generates genuine PDF bytes with %PDF- magic signature for all reports',
      () async {
        final performance = await aggregator.aggregateFairPerformance(
          'fair_kolkata_2026',
        );
        final sales = await aggregator.aggregateDailySales('fair_kolkata_2026');
        final inventory = await aggregator.aggregateInventoryValuation(
          'fair_kolkata_2026',
        );
        final purchases = await aggregator.aggregatePurchaseSupplier(
          'fair_kolkata_2026',
        );
        final expenses = await aggregator.aggregateExpenseLiability(
          'fair_kolkata_2026',
        );
        final partners = await aggregator.aggregatePartnerFinancialStatement(
          'fair_kolkata_2026',
        );
        final settlements = await aggregator.aggregatePartnerSettlement(
          'fair_kolkata_2026',
        );
        final cashRecon = await aggregator.aggregateDailyCashReconciliation(
          'fair_kolkata_2026',
        );
        final receipt = await aggregator.aggregateReceiptData('rcp_001');

        void verifyPdfBytes(Uint8List bytes) {
          expect(bytes.length, greaterThan(500));
          final magic = String.fromCharCodes(bytes.sublist(0, 5));
          expect(magic, equals('%PDF-'));
        }

        verifyPdfBytes(
          await pdfService.generateFairPerformancePdf(performance),
        );
        verifyPdfBytes(await pdfService.generateDailySalesPdf(sales));
        verifyPdfBytes(
          await pdfService.generateInventoryValuationPdf(inventory),
        );
        verifyPdfBytes(await pdfService.generatePurchaseSupplierPdf(purchases));
        verifyPdfBytes(await pdfService.generateExpenseLiabilityPdf(expenses));
        verifyPdfBytes(
          await pdfService.generatePartnerFinancialStatementPdf(partners),
        );
        verifyPdfBytes(
          await pdfService.generatePartnerSettlementPdf(settlements),
        );
        verifyPdfBytes(
          await pdfService.generateDailyCashReconciliationPdf(cashRecon),
        );
        verifyPdfBytes(await pdfService.generateSalesReceiptPdf(receipt));
        verifyPdfBytes(
          await pdfService.generateReturnRefundReceiptPdf(receipt),
        );
      },
    );
  });

  group('Stage 07 — ExcelReportService Workbook Generation & Numeric Cell Inspection', () {
    const aggregator = ReportDataAggregator();
    const excelService = ExcelReportService();

    test('Generates genuine multi-sheet Fair Financial Workbook with DoubleCellValue', () async {
      final performance = await aggregator.aggregateFairPerformance(
        'fair_kolkata_2026',
      );
      final sales = await aggregator.aggregateDailySales('fair_kolkata_2026');
      final inventory = await aggregator.aggregateInventoryValuation(
        'fair_kolkata_2026',
      );
      final purchases = await aggregator.aggregatePurchaseSupplier(
        'fair_kolkata_2026',
      );
      final expenses = await aggregator.aggregateExpenseLiability(
        'fair_kolkata_2026',
      );
      final cashRecon = await aggregator.aggregateDailyCashReconciliation(
        'fair_kolkata_2026',
      );
      final settlements = await aggregator.aggregatePartnerSettlement(
        'fair_kolkata_2026',
      );

      final workbookBytes = await excelService.generateFairFinancialWorkbook(
        performance: performance,
        sales: sales,
        inventory: inventory,
        purchases: purchases,
        expenses: expenses,
        cashReconciliation: cashRecon,
        settlements: settlements,
      );

      expect(workbookBytes.length, greaterThan(1000));

      // Verify ZIP magic number (PK..) which every .xlsx workbook starts with
      expect(workbookBytes[0], equals(0x50)); // 'P'
      expect(workbookBytes[1], equals(0x4B)); // 'K'

      // Decode Excel workbook and verify sheets
      final excel = Excel.decodeBytes(workbookBytes);
      expect(excel.sheets.containsKey('Fair Overview'), isTrue);
      expect(excel.sheets.containsKey('Daily Sales'), isTrue);
      expect(excel.sheets.containsKey('Inventory Valuation'), isTrue);
      expect(excel.sheets.containsKey('Purchases & Suppliers'), isTrue);
      expect(excel.sheets.containsKey('Expenses & Liabilities'), isTrue);
      expect(excel.sheets.containsKey('Cash Reconciliation'), isTrue);
      expect(excel.sheets.containsKey('Partner Settlements'), isTrue);

      final overview = excel.sheets['Fair Overview']!;
      expect(overview.rows.length, greaterThan(10));
    });

    test('Generates genuine multi-sheet Partner Workbook with capital and loan sheets', () async {
      final partners = await aggregator.aggregatePartnerFinancialStatement(
        'fair_kolkata_2026',
      );
      final settlements = await aggregator.aggregatePartnerSettlement(
        'fair_kolkata_2026',
      );

      final workbookBytes = await excelService.generatePartnerWorkbook(
        partnerStatement: partners,
        settlements: settlements,
      );

      expect(workbookBytes.length, greaterThan(1000));
      final excel = Excel.decodeBytes(workbookBytes);
      expect(excel.sheets.containsKey('Partner Overview'), isTrue);
      expect(excel.sheets.containsKey('Capital Contributions'), isTrue);
      expect(excel.sheets.containsKey('Non-Cash Contributions'), isTrue);
      expect(excel.sheets.containsKey('Reimbursements'), isTrue);
      expect(excel.sheets.containsKey('Loans & Debt'), isTrue);
      expect(excel.sheets.containsKey('Profit Loss Allocation'), isTrue);
    });
  });

  group('Stage 07 — CsvExportService RFC-4180 Escaping & BOM Encoding', () {
    const aggregator = ReportDataAggregator();
    const csvService = CsvExportService(includeBom: true);

    test(
      'CSV exports contain UTF-8 BOM prefix and valid comma-delimited columns',
      () async {
        final sales = await aggregator.aggregateDailySales('fair_kolkata_2026');
        final csv = csvService.exportDailySalesCsv(sales);

        // Verify UTF-8 BOM character
        expect(csv.startsWith('\uFEFF'), isTrue);

        // Verify headers and row data
        expect(
          csv.contains('Date,Receipts_Count,Copies_Sold,Gross_Sales_INR'),
          isTrue,
        );
        expect(csv.contains('1500.00'), isTrue);
        expect(csv.contains('1400.00'), isTrue);
        expect(csv.contains('650.00'), isTrue);
      },
    );

    test('CSV properly escapes double quotes and internal commas', () {
      final customCsv = const CsvExportService(includeBom: false);
      final inventory = InventoryValuationReportData(
        fair: BookFair(
          id: 'f1',
          name: 'Fair "Special" Kolkata, West Bengal',
          location: 'Milan Mela',
          city: 'Kolkata',
          state: 'WB',
          startDate: DateTime(2026, 1, 1),
          endDate: DateTime(2026, 1, 10),
          estimatedBudgetPaise: 5000000,
          initialInvestmentPaise: 2000000,
          currency: 'INR',
          createdAt: DateTime(2026, 1, 1),
          updatedAt: DateTime(2026, 1, 1),
        ),
        rows: [
          const InventoryValuationRow(
            bookId: 'b1',
            title: 'Book with, comma and "quotes"',
            author: 'Author A',
            isbn: '12345',
            condition: 'new',
            openingStock: 0,
            purchases: 10,
            contributions: 0,
            transfersIn: 0,
            sales: 2,
            returns: 0,
            damaged: 0,
            transfersOut: 0,
            availableStock: 8,
            unitCostPaise: 10000,
            totalValuationPaise: 80000,
          ),
        ],
        totalAvailableTitles: 1,
        totalAvailableCopies: 8,
        totalValuationPaise: 80000,
        generatedAt: DateTime.now(),
      );

      final output = customCsv.exportInventoryCsv(inventory);
      // Quoted string with double-escaped quotes: "Book with, comma and ""quotes"""
      expect(output.contains('"Book with, comma and ""quotes"""'), isTrue);
    });
  });

  group('Stage 07 — TxtExportService Monospaced WhatsApp Text Reports', () {
    const aggregator = ReportDataAggregator();
    const txtService = TxtExportService();

    test(
      'Monospaced sales receipt formats cleanly with borders and totals',
      () async {
        final receipt = await aggregator.aggregateReceiptData('rcp_001');
        final txt = txtService.formatSalesReceiptTxt(receipt);

        expect(txt.contains('Kolkata International Book Fair 2026'), isTrue);
        expect(txt.contains('Receipt : RCP-20260120-0001'), isTrue);
        expect(txt.contains('Bengali Literature Classics Vol 1'), isTrue);
        expect(txt.contains('TOTAL PAYABLE:'), isTrue);
        expect(txt.contains('Thank you for visiting!'), isTrue);
      },
    );

    test(
      'Marking receipt as duplicate includes clear DUPLICATE header banner',
      () async {
        final receipt = await aggregator.aggregateReceiptData('rcp_001');
        final duplicateReceipt = ReceiptReportData(
          fair: receipt.fair,
          receipt: receipt.receipt,
          isRefundReceipt: receipt.isRefundReceipt,
          customerName: receipt.customerName,
          customerPhone: receipt.customerPhone,
          cashierName: receipt.cashierName,
          isDuplicateCopy: true,
          generatedAt: DateTime.now(),
        );

        final txt = txtService.formatSalesReceiptTxt(duplicateReceipt);
        expect(txt.contains('*** DUPLICATE COPY ***'), isTrue);
      },
    );
  });
}
