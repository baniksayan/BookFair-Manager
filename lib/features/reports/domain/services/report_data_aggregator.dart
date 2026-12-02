import 'dart:convert';

import 'package:bookfair_manager/core/database/app_database.dart';
import 'package:bookfair_manager/core/database/database_exceptions.dart';
import 'package:bookfair_manager/features/accounting/domain/services/accounting_calculator.dart';
import 'package:bookfair_manager/features/book_fairs/domain/entities/book_fair.dart';
import 'package:bookfair_manager/features/book_fairs/domain/entities/investment.dart';
import 'package:bookfair_manager/features/book_fairs/domain/entities/partner.dart';
import 'package:bookfair_manager/features/inventory/domain/entities/stock_movement.dart';
import 'package:bookfair_manager/features/inventory/domain/services/inventory_cost_calculator.dart';
import 'package:bookfair_manager/features/sales/domain/entities/sale_item.dart';
import 'package:bookfair_manager/features/sales/domain/entities/sale_receipt.dart';
import 'package:bookfair_manager/features/settlement/domain/entities/partner_settlement.dart';
import 'package:bookfair_manager/features/settlement/domain/entities/profit_sharing_agreement.dart';
import 'package:bookfair_manager/features/settlement/domain/services/settlement_calculator.dart';

import '../models/report_data_models.dart';
import '../models/report_filter.dart';

/// Centralized data aggregator for BookFair Manager reports.
/// Queries existing Hive collections and applies pure domain calculators
/// (AccountingCalculator & SettlementCalculator) to ensure 100% calculation consistency.
class ReportDataAggregator {
  const ReportDataAggregator({
    this.db = const AppDatabase(),
    this.accountingCalculator = const AccountingCalculator(),
    this.settlementCalculator = const SettlementCalculator(),
  });

  final AppDatabase db;
  final AccountingCalculator accountingCalculator;
  final SettlementCalculator settlementCalculator;

  List<SaleReceipt> _loadReceipts(
    String fairId, {
    ReportFilter filter = const ReportFilter(),
  }) {
    final allReceiptModels = db.salesReceipts.values
        .where((r) => r.fairId == fairId)
        .toList();
    final allItemModels = db.saleItems.values.toList();
    final itemsByReceipt = <String, List<SaleItem>>{};
    for (final itemModel in allItemModels) {
      itemsByReceipt
          .putIfAbsent(itemModel.receiptId, () => [])
          .add(itemModel.toEntity());
    }

    return allReceiptModels
        .map((m) => m.toEntity(items: itemsByReceipt[m.id] ?? const []))
        .where((r) => filter.isWithinDateRange(r.createdAt))
        .toList();
  }

  // ---------------------------------------------------------------------------
  // 1. FAIR PERFORMANCE REPORT
  // ---------------------------------------------------------------------------
  Future<FairPerformanceReportData> aggregateFairPerformance(
    String fairId, {
    ReportFilter filter = const ReportFilter(),
  }) async {
    final fairModel = db.bookFairs.get(fairId);
    if (fairModel == null) {
      throw ValidationException('Fair "$fairId" not found');
    }
    final fair = fairModel.toEntity();

    final allReceipts = _loadReceipts(fairId, filter: filter);

    final validReceipts = allReceipts
        .where((r) => r.paymentStatus != 'cancelled')
        .toList();

    int grossSalesPaise = 0;
    int refundsPaise = 0;
    int totalUnitsSold = 0;
    int totalDiscountsPaise = 0;
    int cogsPaise = 0;
    int provisionalCogsPaise = 0;
    int provisionalRevenuePaise = 0;

    // Resolutions index
    final resolutions = db.provisionalCostResolutions.values
        .where((res) => res.fairId == fairId)
        .map((m) => m.toEntity())
        .toList();
    final resolvedMap = <String, int>{};
    for (final res in resolutions) {
      resolvedMap[res.saleItemId] =
          (resolvedMap[res.saleItemId] ?? 0) + res.reconciledQuantity;
    }

    for (final r in validReceipts) {
      grossSalesPaise += r.subtotalAmountPaise;
      totalDiscountsPaise += r.discountAmountPaise;
      refundsPaise += r.refundedAmountPaise;

      for (final item in r.items) {
        final restockedQty = r.getRestockedReturnQuantityForItem(item.id);
        final netCogsQty = (item.quantity - restockedQty)
            .clamp(0, 999999)
            .toInt();
        final netSoldQty = (item.quantity - item.returnedQuantity)
            .clamp(0, 999999)
            .toInt();
        totalUnitsSold += netSoldQty;

        final effectiveLineNet = item.quantity > 0
            ? ((item.lineTotalPaise * netSoldQty) / item.quantity).round()
            : 0;

        if (item.isCostProvisional) {
          final resolvedQty = resolvedMap[item.id] ?? 0;
          if (resolvedQty >= netSoldQty) {
            final itemResolutions = resolutions.where(
              (cr) => cr.saleItemId == item.id,
            );
            int resolvedCost = 0;
            for (final ir in itemResolutions) {
              resolvedCost += ir.reconciledQuantity * ir.finalUnitCostPaise;
            }
            cogsPaise += resolvedCost;
          } else {
            provisionalCogsPaise += (netCogsQty * item.unitCostPaise);
            provisionalRevenuePaise += effectiveLineNet;
          }
        } else {
          cogsPaise += (netCogsQty * item.unitCostPaise);
        }
      }
    }

    final netSalesRevenuePaise =
        grossSalesPaise - totalDiscountsPaise - refundsPaise;
    final totalCogs = cogsPaise + provisionalCogsPaise;
    final grossProfitPaise = netSalesRevenuePaise - totalCogs;

    // Operating expenses
    final expenses = db.expenses.values
        .where((e) => e.fairId == fairId && !e.isCancelled)
        .map((m) => m.toEntity())
        .where((e) => filter.isWithinDateRange(e.expenseDate))
        .toList();
    final operatingExpensesPaise = expenses.fold<int>(
      0,
      (sum, e) => sum + e.amountPaise,
    );

    final netProfitPaise = grossProfitPaise - operatingExpensesPaise;
    final totalHoldbackPaise = (provisionalRevenuePaise - provisionalCogsPaise)
        .clamp(0, 999999999)
        .toInt();
    final distributableProfitPaise = (netProfitPaise - totalHoldbackPaise)
        .clamp(0, 999999999)
        .toInt();

    // Remaining inventory valuation
    final movements = db.stockMovements.values
        .where((m) => m.fairId == fairId)
        .toList();
    final stockMap = <String, int>{};
    for (final m in movements) {
      final sign = m.toEntity().movementType.isAddition ? 1 : -1;
      stockMap[m.bookId] = (stockMap[m.bookId] ?? 0) + (m.quantity * sign);
    }
    final allPurchaseItemsByBook = <String, List<dynamic>>{};
    for (final item in db.purchaseItems.values) {
      allPurchaseItemsByBook
          .putIfAbsent(item.bookId, () => [])
          .add(item.toEntity());
    }

    int remainingInventoryValuationPaise = 0;
    for (final entry in stockMap.entries) {
      if (entry.value > 0) {
        final bookModel = db.books.get(entry.key);
        if (bookModel == null) continue;
        final book = bookModel.toEntity();
        final purchaseItems =
            (allPurchaseItemsByBook[entry.key] ?? const []).cast();
        final weightedCost =
            InventoryCostCalculator.calculateBookWeightedAverageCostPaise(
              book: book,
              purchaseItemsForBook: purchaseItems.cast(),
            );
        final effectiveCost = weightedCost > 0
            ? weightedCost
            : (book.estimatedCostPaise ?? 0);
        remainingInventoryValuationPaise += entry.value * effectiveCost;
      }
    }

    return FairPerformanceReportData(
      fair: fair,
      grossSalesPaise: grossSalesPaise,
      refundsPaise: refundsPaise,
      netSalesRevenuePaise: netSalesRevenuePaise,
      totalUnitsSold: totalUnitsSold,
      receiptCount: validReceipts.length,
      totalDiscountsPaise: totalDiscountsPaise,
      cogsPaise: cogsPaise,
      grossProfitPaise: grossProfitPaise,
      operatingExpensesPaise: operatingExpensesPaise,
      netProfitPaise: netProfitPaise,
      provisionalCogsPaise: provisionalCogsPaise,
      totalHoldbackPaise: totalHoldbackPaise,
      distributableProfitPaise: distributableProfitPaise,
      remainingInventoryValuationPaise: remainingInventoryValuationPaise,
      isClosed: fair.closingDate != null,
      closingDate: fair.closingDate,
      generatedAt: DateTime.now(),
    );
  }

  // ---------------------------------------------------------------------------
  // 2. DAILY SALES REPORT
  // ---------------------------------------------------------------------------
  Future<DailySalesReportData> aggregateDailySales(
    String fairId, {
    ReportFilter filter = const ReportFilter(),
  }) async {
    final fairModel = db.bookFairs.get(fairId);
    if (fairModel == null) {
      throw ValidationException('Fair "$fairId" not found');
    }
    final fair = fairModel.toEntity();

    final allReceipts = _loadReceipts(
      fairId,
      filter: filter,
    ).where((r) => r.paymentStatus != 'cancelled').toList();

    // Group receipts by YYYY-MM-DD
    final Map<String, List<SaleReceipt>> dateMap = {};
    for (final r in allReceipts) {
      final key =
          '${r.createdAt.year}-${r.createdAt.month.toString().padLeft(2, '0')}-${r.createdAt.day.toString().padLeft(2, '0')}';
      dateMap.putIfAbsent(key, () => []).add(r);
    }

    final rows = <DailySalesRow>[];
    int totalGross = 0;
    int totalDiscounts = 0;
    int totalRefunds = 0;
    int totalNet = 0;
    int totalCash = 0;
    int totalUpi = 0;
    int totalOther = 0;
    int totalGrossProfit = 0;
    int totalUnits = 0;
    int totalReceipts = 0;

    final sortedKeys = dateMap.keys.toList()..sort();
    for (final key in sortedKeys) {
      final receiptsOnDay = dateMap[key]!;
      int dayGross = 0;
      int dayDiscounts = 0;
      int dayRefunds = 0;
      int dayCash = 0;
      int dayUpi = 0;
      int dayOther = 0;
      int dayUnits = 0;
      int dayCogs = 0;

      for (final r in receiptsOnDay) {
        dayGross += r.subtotalAmountPaise;
        dayDiscounts += r.discountAmountPaise;
        dayRefunds += r.refundedAmountPaise;

        // Payment lookup from paymentRecords
        final paymentsForReceipt = db.paymentRecords.values
            .where(
              (p) => p.relatedEntityType == 'sale' && p.relatedEntityId == r.id,
            )
            .toList();

        if (paymentsForReceipt.isNotEmpty) {
          for (final p in paymentsForReceipt) {
            final m = p.paymentMethod.toLowerCase();
            if (m.contains('cash')) {
              dayCash += p.amountPaise;
            } else if (m.contains('upi')) {
              dayUpi += p.amountPaise;
            } else {
              dayOther += p.amountPaise;
            }
          }
        } else {
          // Default to cash if no split records
          dayCash += (r.totalAmountPaise - r.refundedAmountPaise);
        }

        for (final item in r.items) {
          final restocked = r.getRestockedReturnQuantityForItem(item.id);
          final netSold = (item.quantity - item.returnedQuantity)
              .clamp(0, 999999)
              .toInt();
          final netCogs = (item.quantity - restocked).clamp(0, 999999).toInt();
          dayUnits += netSold;
          dayCogs += (netCogs * item.unitCostPaise);
        }
      }

      final dayNet = dayGross - dayDiscounts - dayRefunds;
      final dayGrossProfit = dayNet - dayCogs;
      final sampleDate = receiptsOnDay.first.createdAt;
      final dateOnly = DateTime(
        sampleDate.year,
        sampleDate.month,
        sampleDate.day,
      );

      rows.add(
        DailySalesRow(
          date: dateOnly,
          receiptCount: receiptsOnDay.length,
          totalQuantitySold: dayUnits,
          grossSalesPaise: dayGross,
          discountsPaise: dayDiscounts,
          refundsPaise: dayRefunds,
          netSalesPaise: dayNet,
          cashCollectionsPaise: dayCash,
          upiCollectionsPaise: dayUpi,
          otherCollectionsPaise: dayOther,
          grossProfitPaise: dayGrossProfit,
        ),
      );

      totalGross += dayGross;
      totalDiscounts += dayDiscounts;
      totalRefunds += dayRefunds;
      totalNet += dayNet;
      totalCash += dayCash;
      totalUpi += dayUpi;
      totalOther += dayOther;
      totalGrossProfit += dayGrossProfit;
      totalUnits += dayUnits;
      totalReceipts += receiptsOnDay.length;
    }

    return DailySalesReportData(
      fair: fair,
      rows: rows,
      totalGrossSalesPaise: totalGross,
      totalDiscountsPaise: totalDiscounts,
      totalRefundsPaise: totalRefunds,
      totalNetSalesPaise: totalNet,
      totalCashPaise: totalCash,
      totalUpiPaise: totalUpi,
      totalOtherPaise: totalOther,
      totalGrossProfitPaise: totalGrossProfit,
      totalUnitsSold: totalUnits,
      totalReceipts: totalReceipts,
      generatedAt: DateTime.now(),
    );
  }

  // ---------------------------------------------------------------------------
  // 3. INVENTORY & STOCK VALUATION REPORT
  // ---------------------------------------------------------------------------
  Future<InventoryValuationReportData> aggregateInventoryValuation(
    String fairId, {
    ReportFilter filter = const ReportFilter(),
  }) async {
    final fairModel = db.bookFairs.get(fairId);
    if (fairModel == null) {
      throw ValidationException('Fair "$fairId" not found');
    }
    final fair = fairModel.toEntity();

    final books = db.books.values
        .where((b) => b.fairId == fairId && b.isActive)
        .map((m) => m.toEntity())
        .toList();

    final movements = db.stockMovements.values
        .where((m) => m.fairId == fairId)
        .map((m) => m.toEntity())
        .where((m) => filter.isWithinDateRange(m.movementDate))
        .toList();

    final rows = <InventoryValuationRow>[];
    int totalCopies = 0;
    int totalValuation = 0;

    for (final book in books) {
      final bookMovements = movements
          .where((m) => m.bookId == book.id)
          .toList();

      int opening = 0;
      int purchases = 0;
      int contributions = 0;
      int transfersIn = 0;
      int sales = 0;
      int returns = 0;
      int damaged = 0;
      int transfersOut = 0;

      for (final m in bookMovements) {
        switch (m.movementType) {
          case StockMovementType.openingStock:
            opening += m.quantity;
            break;
          case StockMovementType.purchaseIn:
            purchases += m.quantity;
            break;
          case StockMovementType.partnerContributionIn:
            contributions += m.quantity;
            break;
          case StockMovementType.transferIn:
            transfersIn += m.quantity;
            break;
          case StockMovementType.saleOut:
            sales += m.quantity;
            break;
          case StockMovementType.customerReturnIn:
            returns += m.quantity;
            break;
          case StockMovementType.damaged:
          case StockMovementType.lost:
            damaged += m.quantity;
            break;
          case StockMovementType.transferOut:
          case StockMovementType.supplierReturnOut:
            transfersOut += m.quantity;
            break;
          default:
            if (m.movementType.isAddition) {
              purchases += m.quantity;
            } else {
              damaged += m.quantity;
            }
            break;
        }
      }

      final available =
          (opening + purchases + contributions + transfersIn + returns) -
          (sales + damaged + transfersOut);
      final bookPurchaseItems = db.purchaseItems.values
          .where((item) => item.bookId == book.id)
          .map((item) => item.toEntity())
          .toList();
      final weightedCost =
          InventoryCostCalculator.calculateBookWeightedAverageCostPaise(
            book: book,
            purchaseItemsForBook: bookPurchaseItems,
          );
      final unitCost = weightedCost > 0
          ? weightedCost
          : (book.estimatedCostPaise ?? 0);
      final valuation = available > 0 ? available * unitCost : 0;

      if (available > 0) {
        totalCopies += available;
        totalValuation += valuation;
      }

      final isbnDisplay = (book.isbn13 != null && book.isbn13!.isNotEmpty)
          ? book.isbn13!
          : (book.isbn10 ?? '');

      rows.add(
        InventoryValuationRow(
          bookId: book.id,
          title: book.title,
          author: book.author,
          isbn: isbnDisplay,
          condition: book.condition.displayName,
          openingStock: opening,
          purchases: purchases,
          contributions: contributions,
          transfersIn: transfersIn,
          sales: sales,
          returns: returns,
          damaged: damaged,
          transfersOut: transfersOut,
          availableStock: available,
          unitCostPaise: unitCost,
          totalValuationPaise: valuation,
        ),
      );
    }

    return InventoryValuationReportData(
      fair: fair,
      rows: rows,
      totalAvailableTitles: books.length,
      totalAvailableCopies: totalCopies,
      totalValuationPaise: totalValuation,
      generatedAt: DateTime.now(),
    );
  }

  // ---------------------------------------------------------------------------
  // 4. PURCHASE AND SUPPLIER REPORT
  // ---------------------------------------------------------------------------
  Future<PurchaseSupplierReportData> aggregatePurchaseSupplier(
    String fairId, {
    ReportFilter filter = const ReportFilter(),
  }) async {
    final fairModel = db.bookFairs.get(fairId);
    if (fairModel == null) {
      throw ValidationException('Fair "$fairId" not found');
    }
    final fair = fairModel.toEntity();

    final batches = db.purchaseBatches.values
        .where((b) => b.fairId == fairId)
        .map((m) => m.toEntity())
        .where((b) => filter.isWithinDateRange(b.purchaseDate))
        .where(
          (b) => filter.supplierId == null || b.supplierId == filter.supplierId,
        )
        .toList();

    final rows = <PurchaseSupplierRow>[];
    int totalPurchases = 0;
    int totalPaid = 0;
    int totalOutstanding = 0;
    int totalQty = 0;

    for (final batch in batches) {
      final supplier = batch.supplierId != null
          ? db.suppliers.get(batch.supplierId!)?.toEntity()
          : null;
      final supplierName = supplier?.name ?? 'Direct Vendor';

      final batchPayments = db.paymentRecords.values.where(
        (p) =>
            (p.relatedEntityType == 'purchase' ||
                p.relatedEntityType == 'purchase_batch') &&
            p.relatedEntityId == batch.id,
      );
      int paidAmount = batchPayments.fold<int>(0, (s, p) => s + p.amountPaise);
      if (paidAmount == 0 && batch.paymentStatus.toLowerCase() == 'paid') {
        paidAmount = batch.totalAcquisitionCostPaise;
      }
      final outstandingBalance = (batch.totalAcquisitionCostPaise - paidAmount)
          .clamp(0, 999999999)
          .toInt();

      final items = batch.items;
      final titleSummary =
          items
              .map((it) {
                final book = db.books.get(it.bookId);
                return book?.title ?? 'Book ${it.bookId.substring(0, 6)}';
              })
              .take(3)
              .join(', ') +
          (items.length > 3 ? ' (+${items.length - 3} more)' : '');

      rows.add(
        PurchaseSupplierRow(
          batchId: batch.id,
          batchNumber:
              (batch.invoiceNumber != null && batch.invoiceNumber!.isNotEmpty)
              ? batch.invoiceNumber!
              : batch.id.substring(0, 8).toUpperCase(),
          supplierName: supplierName,
          invoiceNumber: batch.invoiceNumber ?? '',
          purchaseDate: batch.purchaseDate,
          itemCount: items.length,
          totalQuantity: batch.totalQuantity,
          totalPurchaseValuePaise: batch.totalAcquisitionCostPaise,
          paidAmountPaise: paidAmount,
          outstandingBalancePaise: outstandingBalance,
          paymentStatus: batch.paymentStatus,
          titlesSummary: titleSummary,
        ),
      );

      totalPurchases += batch.totalAcquisitionCostPaise;
      totalPaid += paidAmount;
      totalOutstanding += outstandingBalance;
      totalQty += batch.totalQuantity;
    }

    return PurchaseSupplierReportData(
      fair: fair,
      rows: rows,
      totalPurchasesPaise: totalPurchases,
      totalPaidPaise: totalPaid,
      totalOutstandingPaise: totalOutstanding,
      totalQuantityProcured: totalQty,
      generatedAt: DateTime.now(),
    );
  }

  // ---------------------------------------------------------------------------
  // 5. EXPENSE AND LIABILITY REPORT
  // ---------------------------------------------------------------------------
  Future<ExpenseLiabilityReportData> aggregateExpenseLiability(
    String fairId, {
    ReportFilter filter = const ReportFilter(),
  }) async {
    final fairModel = db.bookFairs.get(fairId);
    if (fairModel == null) {
      throw ValidationException('Fair "$fairId" not found');
    }
    final fair = fairModel.toEntity();

    final expenses = db.expenses.values
        .where((e) => e.fairId == fairId && !e.isCancelled)
        .map((m) => m.toEntity())
        .where((e) => filter.isWithinDateRange(e.expenseDate))
        .where(
          (e) =>
              filter.expenseCategoryId == null ||
              e.categoryId == filter.expenseCategoryId,
        )
        .toList();

    final rows = <ExpenseLiabilityRow>[];
    int totalIncurred = 0;
    int totalPaid = 0;
    int totalOutstanding = 0;
    int totalPartnerPaid = 0;

    for (final exp in expenses) {
      final category = db.expenseCategories.get(exp.categoryId)?.toEntity();
      final catName = category?.name ?? 'General Expense';

      String vendorOrPartner = 'General Vendor';
      bool isPaidByPartner = false;
      bool isReimbursed = false;

      if (exp.paidByPartnerId != null && exp.paidByPartnerId!.isNotEmpty) {
        final partner = db.partners.get(exp.paidByPartnerId!)?.toEntity();
        vendorOrPartner = '${partner?.fullName ?? "Partner"} (Personal Disb.)';
        isPaidByPartner = true;
        totalPartnerPaid += exp.amountPaise;

        // Check if reimbursed
        final reimbursements = db.paymentRecords.values.where(
          (p) =>
              p.relatedEntityType == 'reimbursement' &&
              p.recipientPartnerId == exp.paidByPartnerId,
        );
        isReimbursed = reimbursements.isNotEmpty;
      } else if (exp.supplierId != null && exp.supplierId!.isNotEmpty) {
        final supplier = db.suppliers.get(exp.supplierId!);
        if (supplier != null) vendorOrPartner = supplier.name;
      }

      String source = exp.paymentMethod;
      if (exp.paidFromAccountId != null) {
        final acc = db.cashbookAccounts.get(exp.paidFromAccountId!);
        if (acc != null) source = '${acc.accountName} ($source)';
      }

      rows.add(
        ExpenseLiabilityRow(
          expenseId: exp.id,
          title: exp.title,
          categoryName: catName,
          expenseDate: exp.expenseDate,
          vendorOrPartner: vendorOrPartner,
          amountPaise: exp.amountPaise,
          paidAmountPaise: exp.paidAmountPaise,
          outstandingPaise: exp.outstandingAmountPaise,
          paymentSource: source,
          isPaidByPartner: isPaidByPartner,
          isReimbursed: isReimbursed,
        ),
      );

      totalIncurred += exp.amountPaise;
      totalPaid += exp.paidAmountPaise;
      totalOutstanding += exp.outstandingAmountPaise;
    }

    return ExpenseLiabilityReportData(
      fair: fair,
      rows: rows,
      totalIncurredExpensesPaise: totalIncurred,
      totalPaidExpensesPaise: totalPaid,
      totalOutstandingPayablesPaise: totalOutstanding,
      totalPartnerPaidExpensesPaise: totalPartnerPaid,
      generatedAt: DateTime.now(),
    );
  }

  // ---------------------------------------------------------------------------
  // 6. PARTNER FINANCIAL STATEMENT
  // ---------------------------------------------------------------------------
  Future<PartnerFinancialStatementData> aggregatePartnerFinancialStatement(
    String fairId, {
    ReportFilter filter = const ReportFilter(),
  }) async {
    final fairModel = db.bookFairs.get(fairId);
    if (fairModel == null) {
      throw ValidationException('Fair "$fairId" not found');
    }
    final fair = fairModel.toEntity();

    var partners = db.partners.values
        .where((p) => p.fairId == fairId)
        .map((m) => m.toEntity())
        .toList();

    if (filter.partnerId != null) {
      partners = partners.where((p) => p.id == filter.partnerId).toList();
    }

    final expenses = db.expenses.values
        .where((e) => e.fairId == fairId)
        .map((m) => m.toEntity())
        .toList();
    final payments = db.paymentRecords.values
        .where((p) => p.fairId == fairId)
        .map((m) => m.toEntity())
        .toList();
    final investments = db.investments.values
        .where((i) => i.fairId == fairId)
        .map((m) => m.toEntity())
        .toList();
    final loans = db.partnerLoans.values
        .where((l) => l.fairId == fairId)
        .map((m) => m.toEntity())
        .toList();
    final receipts = _loadReceipts(fairId);
    final batches = db.purchaseBatches.values
        .where((b) => b.fairId == fairId)
        .map((m) => m.toEntity())
        .toList();
    final costResolutions = db.provisionalCostResolutions.values
        .where((c) => c.fairId == fairId)
        .map((m) => m.toEntity())
        .toList();

    final agreement = _resolveAgreement(fairId, partners);

    final partnerSettlements = agreement != null
        ? settlementCalculator.calculateFairSettlement(
            fairId: fairId,
            partners: partners,
            expenses: expenses,
            payments: payments,
            investments: investments,
            loans: loans,
            receipts: receipts,
            purchaseBatches: batches,
            costResolutions: costResolutions,
            agreement: agreement,
          )
        : <PartnerSettlement>[];

    final rows = <PartnerFinancialStatementRow>[];
    int totalInv = 0;
    int totalNonCash = 0;
    int totalLoans = 0;
    int totalReimb = 0;
    int totalNetPayable = 0;

    for (final partner in partners) {
      // 1. Investments
      final partnerInvestments = investments.where(
        (i) => i.partnerId == partner.id,
      );
      int cashInv = 0;
      int nonCashInv = 0;
      for (final inv in partnerInvestments) {
        if (inv.contributionType == ContributionType.cash ||
            inv.contributionType == ContributionType.online) {
          cashInv += inv.amountPaise;
        } else {
          nonCashInv += inv.amountPaise;
        }
      }

      // 2. Loans
      final partnerLoans = loans.where((l) => l.partnerId == partner.id);
      int loanAdvances = partnerLoans.fold<int>(
        0,
        (s, l) => s + l.disbursedAmountPaise,
      );
      int loanRepaid = partnerLoans.fold<int>(
        0,
        (s, l) => s + l.repaidAmountPaise,
      );
      int outstandingLoan = (loanAdvances - loanRepaid)
          .clamp(0, 999999999)
          .toInt();

      // 3. Personal expenses & reimbursements
      final duesList = accountingCalculator.calculatePartnerDues(
        partners: [partner],
        expenses: expenses,
        payments: payments,
        investments: investments,
      );
      final dues = duesList.isNotEmpty ? duesList.first : null;
      final personalExpensesPaid = dues?.personallyPaidPaise ?? 0;
      final reimbursementsReceived = dues?.reimbursedPaise ?? 0;
      final outstandingReimbursement = dues?.outstandingReimbursementPaise ?? 0;

      // 4. Settlement metrics
      final settlement = partnerSettlements
          .where((s) => s.partnerId == partner.id)
          .firstOrNull;
      final profitShare = settlement?.profitSharePaise ?? 0;
      final capitalReturn = settlement?.capitalReturnedPaise ?? 0;
      final previousDrawings = settlement?.previousDrawingsPaise ?? 0;
      final distributed = settlement?.totalDistributedPaise ?? 0;
      final netBalance =
          settlement?.netPayablePaise ??
          (outstandingReimbursement +
              outstandingLoan +
              profitShare +
              capitalReturn -
              previousDrawings);

      rows.add(
        PartnerFinancialStatementRow(
          partnerId: partner.id,
          partnerName: partner.fullName,
          cashInvestmentPaise: cashInv,
          nonCashContributionPaise: nonCashInv,
          totalEquityPaise: cashInv + nonCashInv,
          capitalReturnPaise: capitalReturn,
          partnerLoanAdvancesPaise: loanAdvances,
          loanRepaymentsReceivedPaise: loanRepaid,
          outstandingLoanDebtPaise: outstandingLoan,
          personalExpensesPaidPaise: personalExpensesPaid,
          reimbursementsReceivedPaise: reimbursementsReceived,
          outstandingReimbursementsPaise: outstandingReimbursement,
          profitSharePaise: profitShare,
          profitAlreadyDistributedPaise: distributed,
          previousDrawingsPaise: previousDrawings,
          netBalancePaise: netBalance,
        ),
      );

      totalInv += cashInv;
      totalNonCash += nonCashInv;
      totalLoans += outstandingLoan;
      totalReimb += outstandingReimbursement;
      totalNetPayable += netBalance;
    }

    return PartnerFinancialStatementData(
      fair: fair,
      rows: rows,
      totalInvestmentsPaise: totalInv,
      totalNonCashPaise: totalNonCash,
      totalLoansOutstandingPaise: totalLoans,
      totalReimbursementsOutstandingPaise: totalReimb,
      totalNetPayableToPartnersPaise: totalNetPayable,
      generatedAt: DateTime.now(),
    );
  }

  // ---------------------------------------------------------------------------
  // 7. PARTNER SETTLEMENT REPORT
  // ---------------------------------------------------------------------------
  Future<PartnerSettlementReportData> aggregatePartnerSettlement(
    String fairId, {
    ReportFilter filter = const ReportFilter(),
  }) async {
    final fairModel = db.bookFairs.get(fairId);
    if (fairModel == null) {
      throw ValidationException('Fair "$fairId" not found');
    }
    final fair = fairModel.toEntity();

    final partners = db.partners.values
        .where((p) => p.fairId == fairId)
        .map((m) => m.toEntity())
        .toList();

    final expenses = db.expenses.values
        .where((e) => e.fairId == fairId)
        .map((m) => m.toEntity())
        .toList();
    final payments = db.paymentRecords.values
        .where((p) => p.fairId == fairId)
        .map((m) => m.toEntity())
        .toList();
    final investments = db.investments.values
        .where((i) => i.fairId == fairId)
        .map((m) => m.toEntity())
        .toList();
    final loans = db.partnerLoans.values
        .where((l) => l.fairId == fairId)
        .map((m) => m.toEntity())
        .toList();
    final receipts = _loadReceipts(fairId);
    final batches = db.purchaseBatches.values
        .where((b) => b.fairId == fairId)
        .map((m) => m.toEntity())
        .toList();
    final costResolutions = db.provisionalCostResolutions.values
        .where((c) => c.fairId == fairId)
        .map((m) => m.toEntity())
        .toList();

    final agreement = _resolveAgreement(fairId, partners);

    final settlements = agreement != null
        ? settlementCalculator.calculateFairSettlement(
            fairId: fairId,
            partners: partners,
            expenses: expenses,
            payments: payments,
            investments: investments,
            loans: loans,
            receipts: receipts,
            purchaseBatches: batches,
            costResolutions: costResolutions,
            agreement: agreement,
          )
        : <PartnerSettlement>[];

    final rows = <PartnerSettlementRow>[];
    int totalPayable = 0;
    int distributableProfit = 0;

    for (final s in settlements) {
      final p = partners.where((pt) => pt.id == s.partnerId).firstOrNull;
      final pct =
          agreement?.partnerShares[s.partnerId] ?? (100.0 / partners.length);
      distributableProfit += s.profitSharePaise;

      rows.add(
        PartnerSettlementRow(
          partnerId: s.partnerId,
          partnerName: p?.fullName ?? s.partnerId,
          sharePercentage: pct,
          profitOrLossSharePaise: s.profitSharePaise,
          outstandingReimbursementsPaise: s.outstandingReimbursementPaise,
          outstandingLoanPaise: s.outstandingLoanPaise,
          agreedCapitalReturnPaise: s.capitalReturnedPaise,
          previousDrawingsPaise: s.previousDrawingsPaise,
          previousPayoutsPaise: s.totalDistributedPaise,
          netPayablePaise: s.netPayablePaise,
          isApproved: agreement?.isFinalized ?? false,
        ),
      );

      totalPayable += s.netPayablePaise;
    }

    return PartnerSettlementReportData(
      fair: fair,
      agreement: agreement,
      distributableProfitPaise: distributableProfit,
      rows: rows,
      totalSettlementPayablePaise: totalPayable,
      generatedAt: DateTime.now(),
    );
  }

  // ---------------------------------------------------------------------------
  // 8. DAILY CASH AND UPI RECONCILIATION REPORT
  // ---------------------------------------------------------------------------
  Future<DailyCashReconciliationReportData> aggregateDailyCashReconciliation(
    String fairId, {
    ReportFilter filter = const ReportFilter(),
  }) async {
    final fairModel = db.bookFairs.get(fairId);
    if (fairModel == null) {
      throw ValidationException('Fair "$fairId" not found');
    }
    final fair = fairModel.toEntity();

    final reconciliations = db.dailyCashReconciliations.values
        .where((r) => r.fairId == fairId)
        .map((m) => m.toEntity())
        .where((r) => filter.isWithinDateRange(r.reconciliationDate))
        .toList();

    final rows = <DailyCashReconciliationRow>[];
    int totalDiscrepancy = 0;

    for (final r in reconciliations) {
      rows.add(
        DailyCashReconciliationRow(
          reconciliationId: r.id,
          date: r.reconciliationDate,
          openingFloatPaise: r.openingFloatPaise,
          cashSalesPaise: r.cashSalesPaise,
          cashRefundsPaise: r.cashRefundsPaise,
          cashExpensesPaise: r.cashExpensesPaise,
          partnerContributionsPaise: r.cashPartnerContributionsPaise,
          withdrawalsPaise: r.cashWithdrawalsPaise,
          expectedClosingCashPaise: r.expectedClosingCashPaise,
          actualPhysicalCashPaise: r.actualPhysicalCashPaise,
          cashDiscrepancyPaise: r.discrepancyPaise,
          upiSalesPaise: r.upiSalesPaise,
          upiSettledPaise: r.upiSettledPaise,
          upiDiscrepancyPaise: r.upiDiscrepancyPaise,
          reconciledByUserId: r.reconciledByUserId,
        ),
      );

      totalDiscrepancy += r.discrepancyPaise;
    }

    return DailyCashReconciliationReportData(
      fair: fair,
      rows: rows,
      totalDiscrepancyPaise: totalDiscrepancy,
      generatedAt: DateTime.now(),
    );
  }

  // ---------------------------------------------------------------------------
  // 9. FAIR CLOSING REPORT
  // ---------------------------------------------------------------------------
  Future<FairClosingReportData> aggregateFairClosing(String fairId) async {
    final fairModel = db.bookFairs.get(fairId);
    if (fairModel == null) {
      throw ValidationException('Fair "$fairId" not found');
    }
    final fair = fairModel.toEntity();

    final snapshotModel = db.fairClosingSnapshots.values
        .where((s) => s.fairId == fairId)
        .firstOrNull;

    if (snapshotModel == null) {
      throw ValidationException(
        'No closing snapshot found for Fair "$fairId". Fair must be formally closed to generate closing report.',
      );
    }
    final snapshot = snapshotModel.toEntity();

    final Map<String, dynamic> metrics =
        jsonDecode(snapshot.financialMetricsJson) as Map<String, dynamic>;
    final rawStockMap =
        jsonDecode(snapshot.inventoryValuationJson) as Map<String, dynamic>;
    final inventoryValuationMap = rawStockMap.map(
      (k, v) => MapEntry(k, (v as num).toInt()),
    );

    final rawSettlements =
        jsonDecode(snapshot.partnerSettlementsJson) as List<dynamic>;
    final partnerSettlements = rawSettlements.map((json) {
      final map = json as Map<String, dynamic>;
      final partnerId = map['partnerId'] as String? ?? '';
      return PartnerSettlement(
        id: 'settle_${snapshot.id}_$partnerId',
        fairId: fairId,
        partnerId: partnerId,
        partnerName: map['partnerName'] as String? ?? '',
        settlementDate: snapshot.closedAt,
        capitalInvestedPaise:
            (map['capitalInvestedPaise'] as num?)?.toInt() ?? 0,
        nonCashContributionsPaise: 0,
        partnerLoansDisbursedPaise: 0,
        partnerLoansRepaidPaise: 0,
        outstandingLoanPaise:
            (map['outstandingLoanPaise'] as num?)?.toInt() ?? 0,
        personallyPaidExpensesPaise: 0,
        reimbursementsReceivedPaise: 0,
        outstandingReimbursementPaise:
            (map['outstandingReimbursementPaise'] as num?)?.toInt() ?? 0,
        profitSharePercentage: 0,
        profitSharePaise: (map['profitSharePaise'] as num?)?.toInt() ?? 0,
        netPayablePaise: (map['netPayablePaise'] as num?)?.toInt() ?? 0,
        createdAt: snapshot.closedAt,
        updatedAt: snapshot.closedAt,
      );
    }).toList();

    return FairClosingReportData(
      fair: fair,
      snapshot: snapshot,
      financialMetrics: metrics,
      inventoryValuationMap: inventoryValuationMap,
      partnerSettlements: partnerSettlements,
      generatedAt: DateTime.now(),
    );
  }

  // ---------------------------------------------------------------------------
  // 10. SALES & REFUND RECEIPT DATA
  // ---------------------------------------------------------------------------
  Future<ReceiptReportData> aggregateReceiptData(
    String receiptId, {
    bool isDuplicateCopy = false,
  }) async {
    final receiptModel = db.salesReceipts.get(receiptId);
    if (receiptModel == null) {
      throw ValidationException('Sales receipt "$receiptId" not found');
    }
    final items = db.saleItems.values
        .where((i) => i.receiptId == receiptId)
        .map((m) => m.toEntity())
        .toList();
    final receipt = receiptModel.toEntity(items: items);

    final fairModel = db.bookFairs.get(receipt.fairId);
    final fair =
        fairModel?.toEntity() ??
        BookFair(
          id: receipt.fairId,
          name: 'Book Fair',
          location: 'Main Pavilion',
          city: '',
          state: '',
          startDate: receipt.createdAt,
          endDate: receipt.createdAt,
          estimatedBudgetPaise: 0,
          initialInvestmentPaise: 0,
          createdAt: receipt.createdAt,
          updatedAt: receipt.createdAt,
        );

    final isRefund =
        receipt.refundedAmountPaise > 0 ||
        receipt.paymentStatus == 'cancelled' ||
        receipt.paymentStatus == 'fully_refunded';

    final cashierName = (receipt.cashierName.isNotEmpty)
        ? receipt.cashierName
        : (receipt.cashierId != null && receipt.cashierId!.isNotEmpty)
        ? receipt.cashierId!
        : 'Counter Cashier';

    return ReceiptReportData(
      fair: fair,
      receipt: receipt,
      isRefundReceipt: isRefund,
      originalReceiptNumber: isRefund ? receipt.receiptNumber : null,
      customerName: receipt.customerName,
      customerPhone: receipt.customerPhone,
      cashierName: cashierName,
      businessName: 'BookFair Manager',
      isDuplicateCopy: isDuplicateCopy,
      generatedAt: DateTime.now(),
    );
  }

  ProfitSharingAgreement? _resolveAgreement(
    String fairId,
    List<Partner> partners,
  ) {
    final existing = db.profitSharingAgreements.values
        .where((a) => a.fairId == fairId)
        .firstOrNull;
    if (existing != null) {
      return existing.toEntity();
    }
    if (partners.isEmpty) return null;

    final shares = <String, double>{};
    double configuredSum = 0.0;
    for (final p in partners) {
      final pct = p.profitSharingPercentage ?? 0.0;
      shares[p.id] = pct;
      configuredSum += pct;
    }

    if (configuredSum > 0 && (configuredSum - 100.0).abs() <= 0.1) {
      final now = DateTime.now();
      return ProfitSharingAgreement(
        id: 'agr_partners_$fairId',
        fairId: fairId,
        method: ProfitSharingMethod.customPercentage,
        partnerShares: shares,
        effectiveDate: now,
        createdAt: now,
        updatedAt: now,
      );
    }

    return ProfitSharingAgreement.createEqual(
      id: 'agr_equal_$fairId',
      fairId: fairId,
      partnerIds: partners.map((p) => p.id).toList(),
      effectiveDate: DateTime.now(),
    );
  }
}
