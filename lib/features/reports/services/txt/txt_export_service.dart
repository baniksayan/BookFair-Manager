import 'package:intl/intl.dart';

import 'package:bookfair_manager/core/utils/currency_formatter.dart';

import '../../domain/models/report_data_models.dart';

/// Service generating human-readable monospaced plaintext reports and receipts
/// formatted with clean ASCII dividers, ideal for WhatsApp sharing and SMS.
class TxtExportService {
  const TxtExportService({this.businessName = 'BOOKFAIR MANAGER'});

  final String businessName;

  static final DateFormat _dateFormat = DateFormat('dd MMM yyyy, hh:mm a');
  static final DateFormat _dateOnlyFormat = DateFormat('dd MMM yyyy');

  String _divider([int length = 48, String char = '=']) => char * length;

  // 1. Fair Performance TXT
  String formatFairPerformanceTxt(FairPerformanceReportData data) {
    final buffer = StringBuffer();
    buffer.writeln(_divider());
    buffer.writeln(
      businessName.toUpperCase().padLeft((48 + businessName.length) ~/ 2),
    );
    buffer.writeln('FAIR PERFORMANCE REPORT'.padLeft(35));
    buffer.writeln(_divider());
    buffer.writeln('Fair Name    : ${data.fair.name}');
    buffer.writeln('Location     : ${data.fair.location}');
    buffer.writeln('Generated    : ${_dateFormat.format(data.generatedAt)}');
    buffer.writeln('Status       : ${data.isClosed ? "CLOSED" : "ACTIVE"}');
    buffer.writeln(_divider(48, '-'));
    buffer.writeln(
      'Gross POS Sales      : ${CurrencyFormatter.formatPaise(data.grossSalesPaise)}',
    );
    buffer.writeln(
      'Discounts Given      : -${CurrencyFormatter.formatPaise(data.totalDiscountsPaise)}',
    );
    buffer.writeln(
      'Customer Refunds     : -${CurrencyFormatter.formatPaise(data.refundsPaise)}',
    );
    buffer.writeln(
      'Net Sales Revenue    : ${CurrencyFormatter.formatPaise(data.netSalesRevenuePaise)}',
    );
    buffer.writeln('Total Units Sold     : ${data.totalUnitsSold} copies');
    buffer.writeln('Receipts Count       : ${data.receiptCount} receipts');
    buffer.writeln(_divider(48, '-'));
    buffer.writeln(
      'Cost of Goods Sold   : ${CurrencyFormatter.formatPaise(data.cogsPaise)}',
    );
    buffer.writeln(
      'Gross Profit         : ${CurrencyFormatter.formatPaise(data.grossProfitPaise)}',
    );
    buffer.writeln(
      'Operating Expenses   : ${CurrencyFormatter.formatPaise(data.operatingExpensesPaise)}',
    );
    buffer.writeln(
      'Operating Net Profit : ${CurrencyFormatter.formatPaise(data.netProfitPaise)}',
    );
    buffer.writeln(
      'Provisional Holdback : ${CurrencyFormatter.formatPaise(data.totalHoldbackPaise)}',
    );
    buffer.writeln(
      'Distributable Profit : ${CurrencyFormatter.formatPaise(data.distributableProfitPaise)}',
    );
    buffer.writeln(
      'Remaining Stock Val. : ${CurrencyFormatter.formatPaise(data.remainingInventoryValuationPaise)}',
    );
    buffer.writeln(_divider());
    buffer.writeln('Confidential Business Report • Offline Generated');
    return buffer.toString();
  }

  // 2. Daily Sales TXT
  String formatDailySalesTxt(DailySalesReportData data) {
    final buffer = StringBuffer();
    buffer.writeln(_divider(60));
    buffer.writeln('DAILY SALES REPORT — ${data.fair.name}'.toUpperCase());
    buffer.writeln('Generated: ${_dateFormat.format(data.generatedAt)}');
    buffer.writeln(_divider(60));
    buffer.writeln('Date        | Receipts | Copies | Net Sales    | Profit');
    buffer.writeln(_divider(60, '-'));
    for (final r in data.rows) {
      final dateStr = _dateOnlyFormat.format(r.date).padRight(11);
      final recStr = '${r.receiptCount}'.padLeft(8);
      final qtyStr = '${r.totalQuantitySold}'.padLeft(6);
      final netStr = CurrencyFormatter.formatPaise(r.netSalesPaise).padLeft(12);
      final profitStr = CurrencyFormatter.formatPaise(r.grossProfitPaise)
          .padLeft(11);
      buffer.writeln('$dateStr | $recStr | $qtyStr | $netStr | $profitStr');
    }
    buffer.writeln(_divider(60, '-'));
    buffer.writeln(
      'TOTALS      | ${data.totalReceipts.toString().padLeft(8)} | ${data.totalUnitsSold.toString().padLeft(6)} | ${CurrencyFormatter.formatPaise(data.totalNetSalesPaise).padLeft(12)} | ${CurrencyFormatter.formatPaise(data.totalGrossProfitPaise).padLeft(11)}',
    );
    buffer.writeln(_divider(60));
    return buffer.toString();
  }

  // 2b. Inventory Valuation TXT
  String formatInventoryValuationTxt(InventoryValuationReportData data) {
    final buffer = StringBuffer();
    buffer.writeln(_divider(64));
    buffer.writeln(
      'INVENTORY VALUATION & AUDIT — ${data.fair.name}'.toUpperCase(),
    );
    buffer.writeln('Generated: ${_dateFormat.format(data.generatedAt)}');
    buffer.writeln(_divider(64));
    buffer.writeln('Title                    | Stock | Rate     | Valuation');
    buffer.writeln(_divider(64, '-'));
    for (final r in data.rows.take(50)) {
      final title = r.title.length > 24
          ? '${r.title.substring(0, 22)}..'
          : r.title.padRight(24);
      final qty = '${r.availableStock}'.padLeft(5);
      final rate = CurrencyFormatter.formatPaise(r.unitCostPaise).padLeft(8);
      final val = CurrencyFormatter.formatPaise(r.totalValuationPaise)
          .padLeft(10);
      buffer.writeln('$title | $qty | $rate | $val');
    }
    buffer.writeln(_divider(64, '-'));
    buffer.writeln(
      'TOTAL VALUATION: ${CurrencyFormatter.formatPaise(data.totalValuationPaise)} across ${data.totalAvailableCopies} copies',
    );
    buffer.writeln(_divider(64));
    return buffer.toString();
  }

  // 2c. Purchase & Supplier TXT
  String formatPurchasesTxt(PurchaseSupplierReportData data) {
    final buffer = StringBuffer();
    buffer.writeln(_divider(64));
    buffer.writeln(
      'PURCHASE & SUPPLIER AUDIT — ${data.fair.name}'.toUpperCase(),
    );
    buffer.writeln('Generated: ${_dateFormat.format(data.generatedAt)}');
    buffer.writeln(_divider(64));
    for (final r in data.rows.take(50)) {
      buffer.writeln('Batch: ${r.batchNumber} | Supplier: ${r.supplierName}');
      buffer.writeln(
        '  Total Purchases: ${CurrencyFormatter.formatPaise(r.totalPurchaseValuePaise)}',
      );
      buffer.writeln(
        '  Total Paid     : ${CurrencyFormatter.formatPaise(r.paidAmountPaise)}',
      );
      buffer.writeln(
        '  Outstanding    : ${CurrencyFormatter.formatPaise(r.outstandingBalancePaise)}',
      );
    }
    buffer.writeln(_divider(64, '-'));
    buffer.writeln(
      'TOTAL OUTSTANDING PAYABLES: ${CurrencyFormatter.formatPaise(data.totalOutstandingPaise)}',
    );
    buffer.writeln(_divider(64));
    return buffer.toString();
  }

  // 2d. Expense & Liabilities TXT
  String formatExpensesTxt(ExpenseLiabilityReportData data) {
    final buffer = StringBuffer();
    buffer.writeln(_divider(64));
    buffer.writeln('EXPENSES & LIABILITIES — ${data.fair.name}'.toUpperCase());
    buffer.writeln('Generated: ${_dateFormat.format(data.generatedAt)}');
    buffer.writeln(_divider(64));
    for (final r in data.rows.take(50)) {
      buffer.writeln(
        '${r.categoryName.padRight(24)} : ${CurrencyFormatter.formatPaise(r.amountPaise)} (Paid: ${CurrencyFormatter.formatPaise(r.paidAmountPaise)})',
      );
    }
    buffer.writeln(_divider(64, '-'));
    buffer.writeln(
      'TOTAL EXPENSES INCURRED: ${CurrencyFormatter.formatPaise(data.totalIncurredExpensesPaise)}',
    );
    buffer.writeln(_divider(64));
    return buffer.toString();
  }

  // 2e. Fair Closing Audit TXT
  String formatFairClosingAuditTxt(FairClosingReportData data) {
    final buffer = StringBuffer();
    buffer.writeln(_divider(64));
    buffer.writeln(
      'FAIR CLOSING AUDIT SNAPSHOT — ${data.fair.name}'.toUpperCase(),
    );
    buffer.writeln('Snapshot ID: ${data.snapshot.id}');
    buffer.writeln(
      'Closed At  : ${_dateFormat.format(data.snapshot.closedAt)} by ${data.snapshot.closedByUserId}',
    );
    buffer.writeln(_divider(64));
    buffer.writeln(
      'Closing Status: ${data.snapshot.isReopened ? "REOPENED" : "FINAL IMMUTABLE"}',
    );
    buffer.writeln(
      'Partner Settlements: ${data.partnerSettlements.length} partners',
    );
    buffer.writeln(_divider(64));
    return buffer.toString();
  }

  // 3. Partner Financial Statement TXT
  String formatPartnerFinancialStatementTxt(
    PartnerFinancialStatementData data,
  ) {
    final buffer = StringBuffer();
    buffer.writeln(_divider(64));
    buffer.writeln(
      'PARTNER FINANCIAL STATEMENT — ${data.fair.name}'.toUpperCase(),
    );
    buffer.writeln('Generated: ${_dateFormat.format(data.generatedAt)}');
    buffer.writeln(_divider(64));
    for (final r in data.rows) {
      buffer.writeln('Partner: ${r.partnerName.toUpperCase()}');
      buffer.writeln(
        '  Cash Equity Invested     : ${CurrencyFormatter.formatPaise(r.cashInvestmentPaise)}',
      );
      buffer.writeln(
        '  Non-Cash Assets          : ${CurrencyFormatter.formatPaise(r.nonCashContributionPaise)}',
      );
      buffer.writeln(
        '  Total Equity Capital     : ${CurrencyFormatter.formatPaise(r.totalEquityPaise)}',
      );
      buffer.writeln(
        '  Capital Return Agreed    : ${CurrencyFormatter.formatPaise(r.capitalReturnPaise)}',
      );
      buffer.writeln(
        '  Partner Loans Disbursed  : ${CurrencyFormatter.formatPaise(r.partnerLoanAdvancesPaise)}',
      );
      buffer.writeln(
        '  Loan Repayments Received : ${CurrencyFormatter.formatPaise(r.loanRepaymentsReceivedPaise)}',
      );
      buffer.writeln(
        '  Outstanding Loan Debt    : ${CurrencyFormatter.formatPaise(r.outstandingLoanDebtPaise)}',
      );
      buffer.writeln(
        '  Personal Expenses Paid   : ${CurrencyFormatter.formatPaise(r.personalExpensesPaidPaise)}',
      );
      buffer.writeln(
        '  Reimbursements Received  : ${CurrencyFormatter.formatPaise(r.reimbursementsReceivedPaise)}',
      );
      buffer.writeln(
        '  Due Reimbursement        : ${CurrencyFormatter.formatPaise(r.outstandingReimbursementsPaise)}',
      );
      buffer.writeln(
        '  Profit / Loss Share      : ${CurrencyFormatter.formatPaise(r.profitSharePaise)}',
      );
      buffer.writeln(
        '  Previous Drawings Taken  : -${CurrencyFormatter.formatPaise(r.previousDrawingsPaise)}',
      );
      buffer.writeln('  --------------------------------------------');
      buffer.writeln(
        '  NET PAYABLE / RECEIVABLE : ${CurrencyFormatter.formatPaise(r.netBalancePaise)}',
      );
      buffer.writeln();
    }
    buffer.writeln(_divider(64));
    buffer.writeln(
      'Total Net Payable Across Partners: ${CurrencyFormatter.formatPaise(data.totalNetPayableToPartnersPaise)}',
    );
    buffer.writeln(_divider(64));
    return buffer.toString();
  }

  // 4. Partner Settlement TXT
  String formatPartnerSettlementTxt(PartnerSettlementReportData data) {
    final buffer = StringBuffer();
    buffer.writeln(_divider());
    buffer.writeln('PARTNER SETTLEMENT REPORT'.padLeft(35));
    buffer.writeln('Fair: ${data.fair.name}');
    buffer.writeln(
      'Method: ${data.agreement?.method.name.toUpperCase() ?? "EQUAL"}',
    );
    buffer.writeln(
      'Distributable Profit: ${CurrencyFormatter.formatPaise(data.distributableProfitPaise)}',
    );
    buffer.writeln(_divider());
    for (final s in data.rows) {
      buffer.writeln(
        '${s.partnerName} (${s.sharePercentage.toStringAsFixed(1)}%):',
      );
      buffer.writeln(
        '  Profit Share   : ${CurrencyFormatter.formatPaise(s.profitOrLossSharePaise)}',
      );
      buffer.writeln(
        '  Due Reimb.     : ${CurrencyFormatter.formatPaise(s.outstandingReimbursementsPaise)}',
      );
      buffer.writeln(
        '  Due Loan       : ${CurrencyFormatter.formatPaise(s.outstandingLoanPaise)}',
      );
      buffer.writeln(
        '  Capital Return : ${CurrencyFormatter.formatPaise(s.agreedCapitalReturnPaise)}',
      );
      buffer.writeln(
        '  Drawings       : -${CurrencyFormatter.formatPaise(s.previousDrawingsPaise)}',
      );
      buffer.writeln(
        '  Net Payable    : ${CurrencyFormatter.formatPaise(s.netPayablePaise)}',
      );
      buffer.writeln();
    }
    buffer.writeln(_divider());
    buffer.writeln(
      'Total Settlement Payable: ${CurrencyFormatter.formatPaise(data.totalSettlementPayablePaise)}',
    );
    return buffer.toString();
  }

  // 5. Daily Cash Reconciliation TXT
  String formatDailyCashReconciliationTxt(
    DailyCashReconciliationReportData data,
  ) {
    final buffer = StringBuffer();
    buffer.writeln(_divider(56));
    buffer.writeln('DAILY CASH & UPI RECONCILIATION AUDIT');
    buffer.writeln('Fair: ${data.fair.name}');
    buffer.writeln(_divider(56));
    for (final r in data.rows) {
      buffer.writeln(
        'Date: ${_dateOnlyFormat.format(r.date)} (Auditor: ${r.reconciledByUserId})',
      );
      buffer.writeln(
        '  Opening Float   : ${CurrencyFormatter.formatPaise(r.openingFloatPaise)}',
      );
      buffer.writeln(
        '  Cash Sales      : ${CurrencyFormatter.formatPaise(r.cashSalesPaise)}',
      );
      buffer.writeln(
        '  Cash Refunds    : -${CurrencyFormatter.formatPaise(r.cashRefundsPaise)}',
      );
      buffer.writeln(
        '  Cash Expenses   : -${CurrencyFormatter.formatPaise(r.cashExpensesPaise)}',
      );
      buffer.writeln(
        '  Contributions   : ${CurrencyFormatter.formatPaise(r.partnerContributionsPaise)}',
      );
      buffer.writeln(
        '  Withdrawals     : -${CurrencyFormatter.formatPaise(r.withdrawalsPaise)}',
      );
      buffer.writeln(
        '  Expected Cash   : ${CurrencyFormatter.formatPaise(r.expectedClosingCashPaise)}',
      );
      buffer.writeln(
        '  Actual Cash     : ${CurrencyFormatter.formatPaise(r.actualPhysicalCashPaise)}',
      );
      buffer.writeln(
        '  Discrepancy     : ${CurrencyFormatter.formatPaise(r.cashDiscrepancyPaise)} ${r.isDrawerBalanced ? "[BALANCED]" : "[SHORTAGE/SURPLUS]"}',
      );
      buffer.writeln(
        '  UPI Recorded    : ${CurrencyFormatter.formatPaise(r.upiSalesPaise)}',
      );
      buffer.writeln(
        '  UPI Settled     : ${CurrencyFormatter.formatPaise(r.upiSettledPaise)} (Discr: ${CurrencyFormatter.formatPaise(r.upiDiscrepancyPaise)})',
      );
      buffer.writeln();
    }
    buffer.writeln(_divider(56));
    buffer.writeln(
      'Cumulative Discrepancy: ${CurrencyFormatter.formatPaise(data.totalDiscrepancyPaise)}',
    );
    return buffer.toString();
  }

  // 6. Sales Receipt TXT
  String formatSalesReceiptTxt(ReceiptReportData data) {
    final buffer = StringBuffer();
    buffer.writeln(_divider(40));
    buffer.writeln(
      data.businessName.padLeft((40 + data.businessName.length) ~/ 2),
    );
    buffer.writeln(data.fair.name.padLeft((40 + data.fair.name.length) ~/ 2));
    buffer.writeln(
      data.fair.location.padLeft((40 + data.fair.location.length) ~/ 2),
    );
    if (data.isDuplicateCopy) {
      buffer.writeln('*** DUPLICATE COPY ***'.padLeft(31));
    }
    buffer.writeln(_divider(40, '-'));
    buffer.writeln('Receipt : ${data.receipt.receiptNumber}');
    buffer.writeln('Date    : ${_dateFormat.format(data.receipt.createdAt)}');
    buffer.writeln('Cashier : ${data.cashierName}');
    if (data.customerName != null) {
      buffer.writeln('Customer: ${data.customerName}');
    }
    buffer.writeln(_divider(40, '-'));
    buffer.writeln('Items:');
    for (final item in data.receipt.items) {
      buffer.writeln(item.bookTitle);
      final qtyPrice =
          '  ${item.quantity} x ${CurrencyFormatter.formatPaise(item.unitSellingPricePaise)}';
      final total = CurrencyFormatter.formatPaise(item.lineTotalPaise);
      buffer.writeln('$qtyPrice${total.padLeft(40 - qtyPrice.length)}');
    }
    buffer.writeln(_divider(40, '-'));
    final subtotalStr = CurrencyFormatter.formatPaise(
      data.receipt.subtotalAmountPaise,
    );
    buffer.writeln('Subtotal:${subtotalStr.padLeft(31)}');
    if (data.receipt.discountAmountPaise > 0) {
      final discStr =
          '-${CurrencyFormatter.formatPaise(data.receipt.discountAmountPaise)}';
      buffer.writeln('Discount:${discStr.padLeft(31)}');
    }
    buffer.writeln(_divider(40, '='));
    final totalStr = CurrencyFormatter.formatPaise(
      data.receipt.totalAmountPaise,
    );
    buffer.writeln('TOTAL PAYABLE:${totalStr.padLeft(26)}');
    buffer.writeln(_divider(40, '='));
    if (data.receipt.tenderedAmountPaise != null) {
      final tenderStr = CurrencyFormatter.formatPaise(
        data.receipt.tenderedAmountPaise!,
      );
      buffer.writeln('Cash Tendered:${tenderStr.padLeft(26)}');
    }
    if (data.receipt.changeAmountPaise != null) {
      final changeStr = CurrencyFormatter.formatPaise(
        data.receipt.changeAmountPaise!,
      );
      buffer.writeln('Change Returned:${changeStr.padLeft(24)}');
    }
    buffer.writeln();
    buffer.writeln('Thank you for visiting!'.padLeft(31));
    buffer.writeln(_divider(40));
    return buffer.toString();
  }

  // 7. Return & Refund Receipt TXT
  String formatReturnRefundReceiptTxt(ReceiptReportData data) {
    final buffer = StringBuffer();
    buffer.writeln(_divider(40));
    buffer.writeln(
      data.businessName.padLeft((40 + data.businessName.length) ~/ 2),
    );
    buffer.writeln('CUSTOMER RETURN CREDIT NOTE'.padLeft(34));
    buffer.writeln(data.fair.name.padLeft((40 + data.fair.name.length) ~/ 2));
    buffer.writeln(_divider(40, '-'));
    buffer.writeln('Credit Note : CR-${data.receipt.receiptNumber}');
    buffer.writeln('Original Sale: ${data.receipt.receiptNumber}');
    buffer.writeln('Date        : ${_dateFormat.format(DateTime.now())}');
    buffer.writeln('Cashier     : ${data.cashierName}');
    buffer.writeln(_divider(40, '-'));
    buffer.writeln('Returned Items:');
    for (final item in data.receipt.items.where(
      (i) => i.returnedQuantity > 0,
    )) {
      buffer.writeln('${item.returnedQuantity}x ${item.bookTitle}');
      final refundVal =
          '-${CurrencyFormatter.formatPaise(item.returnedQuantity * item.unitSellingPricePaise)}';
      buffer.writeln(''.padLeft(40 - refundVal.length) + refundVal);
    }
    buffer.writeln(_divider(40, '='));
    final totalRefund = CurrencyFormatter.formatPaise(
      data.receipt.refundedAmountPaise,
    );
    buffer.writeln('TOTAL REFUND PAID:${totalRefund.padLeft(22)}');
    buffer.writeln(_divider(40, '='));
    buffer.writeln('Refund settled via Cash / POS reversal.'.padLeft(39));
    buffer.writeln(_divider(40));
    return buffer.toString();
  }
}
