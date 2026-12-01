import 'package:flutter/foundation.dart';

import '../../../book_fairs/domain/entities/book_fair.dart';
import '../../../sales/domain/entities/sale_receipt.dart';
import '../../../settlement/domain/entities/fair_closing_snapshot.dart';
import '../../../settlement/domain/entities/partner_settlement.dart';
import '../../../settlement/domain/entities/profit_sharing_agreement.dart';

/// 1. Fair Performance Report Aggregate
@immutable
class FairPerformanceReportData {
  const FairPerformanceReportData({
    required this.fair,
    required this.grossSalesPaise,
    required this.refundsPaise,
    required this.netSalesRevenuePaise,
    required this.totalUnitsSold,
    required this.receiptCount,
    required this.totalDiscountsPaise,
    required this.cogsPaise,
    required this.grossProfitPaise,
    required this.operatingExpensesPaise,
    required this.netProfitPaise,
    required this.provisionalCogsPaise,
    required this.totalHoldbackPaise,
    required this.distributableProfitPaise,
    required this.remainingInventoryValuationPaise,
    required this.isClosed,
    this.closingDate,
    required this.generatedAt,
  });

  final BookFair fair;
  final int grossSalesPaise;
  final int refundsPaise;
  final int netSalesRevenuePaise;
  final int totalUnitsSold;
  final int receiptCount;
  final int totalDiscountsPaise;
  final int cogsPaise;
  final int grossProfitPaise;
  final int operatingExpensesPaise;
  final int netProfitPaise;
  final int provisionalCogsPaise;
  final int totalHoldbackPaise;
  final int distributableProfitPaise;
  final int remainingInventoryValuationPaise;
  final bool isClosed;
  final DateTime? closingDate;
  final DateTime generatedAt;
}

/// 2. Daily Sales Report Aggregate & Row
@immutable
class DailySalesRow {
  const DailySalesRow({
    required this.date,
    required this.receiptCount,
    required this.totalQuantitySold,
    required this.grossSalesPaise,
    required this.discountsPaise,
    required this.refundsPaise,
    required this.netSalesPaise,
    required this.cashCollectionsPaise,
    required this.upiCollectionsPaise,
    required this.otherCollectionsPaise,
    required this.grossProfitPaise,
  });

  final DateTime date;
  final int receiptCount;
  final int totalQuantitySold;
  final int grossSalesPaise;
  final int discountsPaise;
  final int refundsPaise;
  final int netSalesPaise;
  final int cashCollectionsPaise;
  final int upiCollectionsPaise;
  final int otherCollectionsPaise;
  final int grossProfitPaise;
}

@immutable
class DailySalesReportData {
  const DailySalesReportData({
    required this.fair,
    required this.rows,
    required this.totalGrossSalesPaise,
    required this.totalDiscountsPaise,
    required this.totalRefundsPaise,
    required this.totalNetSalesPaise,
    required this.totalCashPaise,
    required this.totalUpiPaise,
    required this.totalOtherPaise,
    required this.totalGrossProfitPaise,
    required this.totalUnitsSold,
    required this.totalReceipts,
    required this.generatedAt,
  });

  final BookFair fair;
  final List<DailySalesRow> rows;
  final int totalGrossSalesPaise;
  final int totalDiscountsPaise;
  final int totalRefundsPaise;
  final int totalNetSalesPaise;
  final int totalCashPaise;
  final int totalUpiPaise;
  final int totalOtherPaise;
  final int totalGrossProfitPaise;
  final int totalUnitsSold;
  final int totalReceipts;
  final DateTime generatedAt;
}

/// 3. Inventory & Stock Valuation Report Aggregate & Row
@immutable
class InventoryValuationRow {
  const InventoryValuationRow({
    required this.bookId,
    required this.title,
    required this.author,
    required this.isbn,
    required this.condition,
    required this.openingStock,
    required this.purchases,
    required this.contributions,
    required this.transfersIn,
    required this.sales,
    required this.returns,
    required this.damaged,
    required this.transfersOut,
    required this.availableStock,
    required this.unitCostPaise,
    required this.totalValuationPaise,
  });

  final String bookId;
  final String title;
  final String author;
  final String isbn;
  final String condition;
  final int openingStock;
  final int purchases;
  final int contributions;
  final int transfersIn;
  final int sales;
  final int returns;
  final int damaged;
  final int transfersOut;
  final int availableStock;
  final int unitCostPaise;
  final int totalValuationPaise;
}

@immutable
class InventoryValuationReportData {
  const InventoryValuationReportData({
    required this.fair,
    required this.rows,
    required this.totalAvailableTitles,
    required this.totalAvailableCopies,
    required this.totalValuationPaise,
    required this.generatedAt,
  });

  final BookFair fair;
  final List<InventoryValuationRow> rows;
  final int totalAvailableTitles;
  final int totalAvailableCopies;
  final int totalValuationPaise;
  final DateTime generatedAt;
}

/// 4. Purchase and Supplier Report Aggregate & Row
@immutable
class PurchaseSupplierRow {
  const PurchaseSupplierRow({
    required this.batchId,
    required this.batchNumber,
    required this.supplierName,
    required this.invoiceNumber,
    required this.purchaseDate,
    required this.itemCount,
    required this.totalQuantity,
    required this.totalPurchaseValuePaise,
    required this.paidAmountPaise,
    required this.outstandingBalancePaise,
    required this.paymentStatus,
    this.titlesSummary = '',
  });

  final String batchId;
  final String batchNumber;
  final String supplierName;
  final String invoiceNumber;
  final DateTime purchaseDate;
  final int itemCount;
  final int totalQuantity;
  final int totalPurchaseValuePaise;
  final int paidAmountPaise;
  final int outstandingBalancePaise;
  final String paymentStatus;
  final String titlesSummary;
}

@immutable
class PurchaseSupplierReportData {
  const PurchaseSupplierReportData({
    required this.fair,
    required this.rows,
    required this.totalPurchasesPaise,
    required this.totalPaidPaise,
    required this.totalOutstandingPaise,
    required this.totalQuantityProcured,
    required this.generatedAt,
  });

  final BookFair fair;
  final List<PurchaseSupplierRow> rows;
  final int totalPurchasesPaise;
  final int totalPaidPaise;
  final int totalOutstandingPaise;
  final int totalQuantityProcured;
  final DateTime generatedAt;
}

/// 5. Expense and Liability Report Aggregate & Row
@immutable
class ExpenseLiabilityRow {
  const ExpenseLiabilityRow({
    required this.expenseId,
    required this.title,
    required this.categoryName,
    required this.expenseDate,
    required this.vendorOrPartner,
    required this.amountPaise,
    required this.paidAmountPaise,
    required this.outstandingPaise,
    required this.paymentSource,
    required this.isPaidByPartner,
    required this.isReimbursed,
  });

  final String expenseId;
  final String title;
  final String categoryName;
  final DateTime expenseDate;
  final String vendorOrPartner;
  final int amountPaise;
  final int paidAmountPaise;
  final int outstandingPaise;
  final String paymentSource;
  final bool isPaidByPartner;
  final bool isReimbursed;
}

@immutable
class ExpenseLiabilityReportData {
  const ExpenseLiabilityReportData({
    required this.fair,
    required this.rows,
    required this.totalIncurredExpensesPaise,
    required this.totalPaidExpensesPaise,
    required this.totalOutstandingPayablesPaise,
    required this.totalPartnerPaidExpensesPaise,
    required this.generatedAt,
  });

  final BookFair fair;
  final List<ExpenseLiabilityRow> rows;
  final int totalIncurredExpensesPaise;
  final int totalPaidExpensesPaise;
  final int totalOutstandingPayablesPaise;
  final int totalPartnerPaidExpensesPaise;
  final DateTime generatedAt;
}

/// 6. Partner Financial Statement Aggregate & Row
@immutable
class PartnerFinancialStatementRow {
  const PartnerFinancialStatementRow({
    required this.partnerId,
    required this.partnerName,
    required this.cashInvestmentPaise,
    required this.nonCashContributionPaise,
    required this.totalEquityPaise,
    required this.capitalReturnPaise,
    required this.partnerLoanAdvancesPaise,
    required this.loanRepaymentsReceivedPaise,
    required this.outstandingLoanDebtPaise,
    required this.personalExpensesPaidPaise,
    required this.reimbursementsReceivedPaise,
    required this.outstandingReimbursementsPaise,
    required this.profitSharePaise,
    required this.profitAlreadyDistributedPaise,
    required this.previousDrawingsPaise,
    required this.netBalancePaise,
  });

  final String partnerId;
  final String partnerName;
  final int cashInvestmentPaise;
  final int nonCashContributionPaise;
  final int totalEquityPaise;
  final int capitalReturnPaise;
  final int partnerLoanAdvancesPaise;
  final int loanRepaymentsReceivedPaise;
  final int outstandingLoanDebtPaise;
  final int personalExpensesPaidPaise;
  final int reimbursementsReceivedPaise;
  final int outstandingReimbursementsPaise;
  final int profitSharePaise;
  final int profitAlreadyDistributedPaise;
  final int previousDrawingsPaise;
  final int netBalancePaise;

  bool get isNetPayable => netBalancePaise > 0;
  bool get isNetReceivable => netBalancePaise < 0;
  bool get isBalanced => netBalancePaise == 0;
}

@immutable
class PartnerFinancialStatementData {
  const PartnerFinancialStatementData({
    required this.fair,
    required this.rows,
    required this.totalInvestmentsPaise,
    required this.totalNonCashPaise,
    required this.totalLoansOutstandingPaise,
    required this.totalReimbursementsOutstandingPaise,
    required this.totalNetPayableToPartnersPaise,
    required this.generatedAt,
  });

  final BookFair fair;
  final List<PartnerFinancialStatementRow> rows;
  final int totalInvestmentsPaise;
  final int totalNonCashPaise;
  final int totalLoansOutstandingPaise;
  final int totalReimbursementsOutstandingPaise;
  final int totalNetPayableToPartnersPaise;
  final DateTime generatedAt;
}

/// 7. Partner Settlement Report Aggregate & Row
@immutable
class PartnerSettlementRow {
  const PartnerSettlementRow({
    required this.partnerId,
    required this.partnerName,
    required this.sharePercentage,
    required this.profitOrLossSharePaise,
    required this.outstandingReimbursementsPaise,
    required this.outstandingLoanPaise,
    required this.agreedCapitalReturnPaise,
    required this.previousDrawingsPaise,
    required this.previousPayoutsPaise,
    required this.netPayablePaise,
    required this.isApproved,
  });

  final String partnerId;
  final String partnerName;
  final double sharePercentage;
  final int profitOrLossSharePaise;
  final int outstandingReimbursementsPaise;
  final int outstandingLoanPaise;
  final int agreedCapitalReturnPaise;
  final int previousDrawingsPaise;
  final int previousPayoutsPaise;
  final int netPayablePaise;
  final bool isApproved;
}

@immutable
class PartnerSettlementReportData {
  const PartnerSettlementReportData({
    required this.fair,
    required this.agreement,
    required this.distributableProfitPaise,
    required this.rows,
    required this.totalSettlementPayablePaise,
    required this.generatedAt,
  });

  final BookFair fair;
  final ProfitSharingAgreement? agreement;
  final int distributableProfitPaise;
  final List<PartnerSettlementRow> rows;
  final int totalSettlementPayablePaise;
  final DateTime generatedAt;
}

/// 8. Daily Cash & UPI Reconciliation Report Aggregate & Row
@immutable
class DailyCashReconciliationRow {
  const DailyCashReconciliationRow({
    required this.reconciliationId,
    required this.date,
    required this.openingFloatPaise,
    required this.cashSalesPaise,
    required this.cashRefundsPaise,
    required this.cashExpensesPaise,
    required this.partnerContributionsPaise,
    required this.withdrawalsPaise,
    required this.expectedClosingCashPaise,
    required this.actualPhysicalCashPaise,
    required this.cashDiscrepancyPaise,
    required this.upiSalesPaise,
    required this.upiSettledPaise,
    required this.upiDiscrepancyPaise,
    required this.reconciledByUserId,
  });

  final String reconciliationId;
  final DateTime date;
  final int openingFloatPaise;
  final int cashSalesPaise;
  final int cashRefundsPaise;
  final int cashExpensesPaise;
  final int partnerContributionsPaise;
  final int withdrawalsPaise;
  final int expectedClosingCashPaise;
  final int actualPhysicalCashPaise;
  final int cashDiscrepancyPaise;
  final int upiSalesPaise;
  final int upiSettledPaise;
  final int upiDiscrepancyPaise;
  final String reconciledByUserId;

  bool get isDrawerBalanced => cashDiscrepancyPaise == 0;
  bool get isUpiBalanced => upiDiscrepancyPaise == 0;
  bool get isFullyReconciled => isDrawerBalanced && isUpiBalanced;
}

@immutable
class DailyCashReconciliationReportData {
  const DailyCashReconciliationReportData({
    required this.fair,
    required this.rows,
    required this.totalDiscrepancyPaise,
    required this.generatedAt,
  });

  final BookFair fair;
  final List<DailyCashReconciliationRow> rows;
  final int totalDiscrepancyPaise;
  final DateTime generatedAt;
}

/// 9. Fair Closing Report Aggregate
@immutable
class FairClosingReportData {
  const FairClosingReportData({
    required this.fair,
    required this.snapshot,
    required this.financialMetrics,
    required this.inventoryValuationMap,
    required this.partnerSettlements,
    required this.generatedAt,
  });

  final BookFair fair;
  final FairClosingSnapshot snapshot;
  final Map<String, dynamic> financialMetrics;
  final Map<String, int> inventoryValuationMap;
  final List<PartnerSettlement> partnerSettlements;
  final DateTime generatedAt;
}

/// 10. Receipt Data (Sales & Returns)
@immutable
class ReceiptReportData {
  const ReceiptReportData({
    required this.fair,
    required this.receipt,
    required this.isRefundReceipt,
    this.originalReceiptNumber,
    this.customerName,
    this.customerPhone,
    this.cashierName = 'Cashier',
    this.businessName = 'BookFair Manager',
    this.contactDetails = '',
    this.isDuplicateCopy = false,
    required this.generatedAt,
  });

  final BookFair fair;
  final SaleReceipt receipt;
  final bool isRefundReceipt;
  final String? originalReceiptNumber;
  final String? customerName;
  final String? customerPhone;
  final String cashierName;
  final String businessName;
  final String contactDetails;
  final bool isDuplicateCopy;
  final DateTime generatedAt;
}
