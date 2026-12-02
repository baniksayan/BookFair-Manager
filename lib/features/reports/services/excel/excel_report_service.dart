import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:intl/intl.dart';

import '../../domain/models/report_data_models.dart';

/// Professional multi-sheet Excel (.xlsx) workbook generator for BookFair Manager.
/// Stores genuine numeric cells (DoubleCellValue for INR, IntCellValue for counts)
/// allowing seamless auditing, formula calculations, and spreadsheet aggregation.
class ExcelReportService {
  const ExcelReportService();

  static final DateFormat _dateFormat = DateFormat('yyyy-MM-dd HH:mm');
  static final DateFormat _dateOnlyFormat = DateFormat('yyyy-MM-dd');

  // ---------------------------------------------------------------------------
  // 1. COMPREHENSIVE FAIR FINANCIAL WORKBOOK
  // ---------------------------------------------------------------------------
  Future<Uint8List> generateFairFinancialWorkbook({
    required FairPerformanceReportData performance,
    required DailySalesReportData sales,
    required InventoryValuationReportData inventory,
    required PurchaseSupplierReportData purchases,
    required ExpenseLiabilityReportData expenses,
    required DailyCashReconciliationReportData cashReconciliation,
    required PartnerSettlementReportData settlements,
    FairClosingReportData? closing,
  }) async {
    final excel = Excel.createExcel();

    // 1. Fair Overview
    final overviewSheet = excel['Fair Overview'];
    overviewSheet.appendRow([
      TextCellValue('BOOKFAIR MANAGER — FAIR OVERVIEW & FINANCIAL SUMMARY'),
    ]);
    overviewSheet.appendRow([
      TextCellValue('Fair Name'),
      TextCellValue(performance.fair.name),
    ]);
    overviewSheet.appendRow([
      TextCellValue('Location'),
      TextCellValue(performance.fair.location),
    ]);
    overviewSheet.appendRow([
      TextCellValue('City & State'),
      TextCellValue(() {
        final parts = [
          performance.fair.city.trim(),
          performance.fair.state.trim(),
        ].where((s) => s.isNotEmpty).toList();
        return parts.isEmpty ? '-' : parts.join(', ');
      }()),
    ]);
    overviewSheet.appendRow([
      TextCellValue('Start Date'),
      TextCellValue(_dateOnlyFormat.format(performance.fair.startDate)),
    ]);
    overviewSheet.appendRow([
      TextCellValue('End Date'),
      TextCellValue(_dateOnlyFormat.format(performance.fair.endDate)),
    ]);
    overviewSheet.appendRow([
      TextCellValue('Closing Status'),
      TextCellValue(performance.isClosed ? 'FORMALLY CLOSED' : 'ACTIVE'),
    ]);
    overviewSheet.appendRow([
      TextCellValue('Report Generated'),
      TextCellValue(_dateFormat.format(performance.generatedAt)),
    ]);
    overviewSheet.appendRow([]);
    overviewSheet.appendRow([
      TextCellValue('Metric Description'),
      TextCellValue('Amount (INR)'),
    ]);
    overviewSheet.appendRow([
      TextCellValue('Gross POS Sales'),
      DoubleCellValue(performance.grossSalesPaise / 100.0),
    ]);
    overviewSheet.appendRow([
      TextCellValue('Discounts Given'),
      DoubleCellValue(performance.totalDiscountsPaise / 100.0),
    ]);
    overviewSheet.appendRow([
      TextCellValue('Customer Refunds'),
      DoubleCellValue(performance.refundsPaise / 100.0),
    ]);
    overviewSheet.appendRow([
      TextCellValue('Net Sales Revenue'),
      DoubleCellValue(performance.netSalesRevenuePaise / 100.0),
    ]);
    overviewSheet.appendRow([
      TextCellValue('Cost of Goods Sold (COGS)'),
      DoubleCellValue(performance.cogsPaise / 100.0),
    ]);
    overviewSheet.appendRow([
      TextCellValue('Gross Operating Profit'),
      DoubleCellValue(performance.grossProfitPaise / 100.0),
    ]);
    overviewSheet.appendRow([
      TextCellValue('Operating Expenses Incurred'),
      DoubleCellValue(performance.operatingExpensesPaise / 100.0),
    ]);
    overviewSheet.appendRow([
      TextCellValue('Operating Net Profit'),
      DoubleCellValue(performance.netProfitPaise / 100.0),
    ]);
    overviewSheet.appendRow([
      TextCellValue('Provisional Cost Holdback'),
      DoubleCellValue(performance.totalHoldbackPaise / 100.0),
    ]);
    overviewSheet.appendRow([
      TextCellValue('Distributable Profit'),
      DoubleCellValue(performance.distributableProfitPaise / 100.0),
    ]);
    overviewSheet.appendRow([
      TextCellValue('Remaining Inventory Valuation'),
      DoubleCellValue(performance.remainingInventoryValuationPaise / 100.0),
    ]);

    // 2. Daily Sales
    final salesSheet = excel['Daily Sales'];
    salesSheet.appendRow([
      TextCellValue('Date'),
      TextCellValue('Receipts'),
      TextCellValue('Units Sold'),
      TextCellValue('Gross Sales (INR)'),
      TextCellValue('Discounts (INR)'),
      TextCellValue('Refunds (INR)'),
      TextCellValue('Net Sales (INR)'),
      TextCellValue('Cash (INR)'),
      TextCellValue('UPI (INR)'),
      TextCellValue('Other (INR)'),
      TextCellValue('Gross Profit (INR)'),
    ]);
    for (final r in sales.rows) {
      salesSheet.appendRow([
        TextCellValue(_dateOnlyFormat.format(r.date)),
        IntCellValue(r.receiptCount),
        IntCellValue(r.totalQuantitySold),
        DoubleCellValue(r.grossSalesPaise / 100.0),
        DoubleCellValue(r.discountsPaise / 100.0),
        DoubleCellValue(r.refundsPaise / 100.0),
        DoubleCellValue(r.netSalesPaise / 100.0),
        DoubleCellValue(r.cashCollectionsPaise / 100.0),
        DoubleCellValue(r.upiCollectionsPaise / 100.0),
        DoubleCellValue(r.otherCollectionsPaise / 100.0),
        DoubleCellValue(r.grossProfitPaise / 100.0),
      ]);
    }

    // 3. Inventory Valuation
    final invSheet = excel['Inventory Valuation'];
    invSheet.appendRow([
      TextCellValue('Book Title'),
      TextCellValue('Author'),
      TextCellValue('ISBN'),
      TextCellValue('Condition'),
      TextCellValue('Opening Stock'),
      TextCellValue('Purchases'),
      TextCellValue('Contributions'),
      TextCellValue('Transfers In'),
      TextCellValue('Sales'),
      TextCellValue('Returns'),
      TextCellValue('Damaged/Lost'),
      TextCellValue('Transfers Out'),
      TextCellValue('Closing Stock'),
      TextCellValue('Unit Cost (INR)'),
      TextCellValue('Total Valuation (INR)'),
    ]);
    for (final r in inventory.rows) {
      invSheet.appendRow([
        TextCellValue(r.title),
        TextCellValue(r.author),
        TextCellValue(r.isbn),
        TextCellValue(r.condition),
        IntCellValue(r.openingStock),
        IntCellValue(r.purchases),
        IntCellValue(r.contributions),
        IntCellValue(r.transfersIn),
        IntCellValue(r.sales),
        IntCellValue(r.returns),
        IntCellValue(r.damaged),
        IntCellValue(r.transfersOut),
        IntCellValue(r.availableStock),
        DoubleCellValue(r.unitCostPaise / 100.0),
        DoubleCellValue(r.totalValuationPaise / 100.0),
      ]);
    }

    // 4. Purchases & Suppliers
    final purSheet = excel['Purchases & Suppliers'];
    purSheet.appendRow([
      TextCellValue('Batch / Invoice'),
      TextCellValue('Supplier Name'),
      TextCellValue('Purchase Date'),
      TextCellValue('Quantity'),
      TextCellValue('Total Value (INR)'),
      TextCellValue('Paid Amount (INR)'),
      TextCellValue('Outstanding (INR)'),
      TextCellValue('Payment Status'),
      TextCellValue('Sample Titles'),
    ]);
    for (final r in purchases.rows) {
      purSheet.appendRow([
        TextCellValue(r.batchNumber),
        TextCellValue(r.supplierName),
        TextCellValue(_dateOnlyFormat.format(r.purchaseDate)),
        IntCellValue(r.totalQuantity),
        DoubleCellValue(r.totalPurchaseValuePaise / 100.0),
        DoubleCellValue(r.paidAmountPaise / 100.0),
        DoubleCellValue(r.outstandingBalancePaise / 100.0),
        TextCellValue(r.paymentStatus),
        TextCellValue(r.titlesSummary),
      ]);
    }

    // 5. Expenses & Liabilities
    final expSheet = excel['Expenses & Liabilities'];
    expSheet.appendRow([
      TextCellValue('Expense Title'),
      TextCellValue('Category'),
      TextCellValue('Date'),
      TextCellValue('Vendor / Partner'),
      TextCellValue('Incurred Amount (INR)'),
      TextCellValue('Paid Amount (INR)'),
      TextCellValue('Outstanding Payable (INR)'),
      TextCellValue('Payment Source'),
      TextCellValue('Partner Disbursed'),
      TextCellValue('Reimbursed'),
    ]);
    for (final r in expenses.rows) {
      expSheet.appendRow([
        TextCellValue(r.title),
        TextCellValue(r.categoryName),
        TextCellValue(_dateOnlyFormat.format(r.expenseDate)),
        TextCellValue(r.vendorOrPartner),
        DoubleCellValue(r.amountPaise / 100.0),
        DoubleCellValue(r.paidAmountPaise / 100.0),
        DoubleCellValue(r.outstandingPaise / 100.0),
        TextCellValue(r.paymentSource),
        TextCellValue(r.isPaidByPartner ? 'YES' : 'NO'),
        TextCellValue(r.isReimbursed ? 'YES' : 'NO'),
      ]);
    }

    // 6. Cash Reconciliation
    final cashSheet = excel['Cash Reconciliation'];
    cashSheet.appendRow([
      TextCellValue('Date'),
      TextCellValue('Opening Float (INR)'),
      TextCellValue('Cash Sales (INR)'),
      TextCellValue('Cash Refunds (INR)'),
      TextCellValue('Cash Expenses (INR)'),
      TextCellValue('Contributions (INR)'),
      TextCellValue('Withdrawals (INR)'),
      TextCellValue('Expected Cash (INR)'),
      TextCellValue('Physical Count (INR)'),
      TextCellValue('Cash Discrepancy (INR)'),
      TextCellValue('UPI Sales (INR)'),
      TextCellValue('UPI Settled (INR)'),
      TextCellValue('UPI Discrepancy (INR)'),
      TextCellValue('Reconciled By'),
    ]);
    for (final r in cashReconciliation.rows) {
      cashSheet.appendRow([
        TextCellValue(_dateOnlyFormat.format(r.date)),
        DoubleCellValue(r.openingFloatPaise / 100.0),
        DoubleCellValue(r.cashSalesPaise / 100.0),
        DoubleCellValue(r.cashRefundsPaise / 100.0),
        DoubleCellValue(r.cashExpensesPaise / 100.0),
        DoubleCellValue(r.partnerContributionsPaise / 100.0),
        DoubleCellValue(r.withdrawalsPaise / 100.0),
        DoubleCellValue(r.expectedClosingCashPaise / 100.0),
        DoubleCellValue(r.actualPhysicalCashPaise / 100.0),
        DoubleCellValue(r.cashDiscrepancyPaise / 100.0),
        DoubleCellValue(r.upiSalesPaise / 100.0),
        DoubleCellValue(r.upiSettledPaise / 100.0),
        DoubleCellValue(r.upiDiscrepancyPaise / 100.0),
        TextCellValue(r.reconciledByUserId),
      ]);
    }

    // 7. Partner Settlements
    final settleSheet = excel['Partner Settlements'];
    settleSheet.appendRow([
      TextCellValue('Partner Name'),
      TextCellValue('Share Percentage'),
      TextCellValue('Profit / Loss Share (INR)'),
      TextCellValue('Due Reimbursements (INR)'),
      TextCellValue('Due Loan Debt (INR)'),
      TextCellValue('Capital Return (INR)'),
      TextCellValue('Previous Drawings (INR)'),
      TextCellValue('Previous Payouts (INR)'),
      TextCellValue('Net Payable Balance (INR)'),
      TextCellValue('Approved'),
    ]);
    for (final r in settlements.rows) {
      settleSheet.appendRow([
        TextCellValue(r.partnerName),
        DoubleCellValue(r.sharePercentage),
        DoubleCellValue(r.profitOrLossSharePaise / 100.0),
        DoubleCellValue(r.outstandingReimbursementsPaise / 100.0),
        DoubleCellValue(r.outstandingLoanPaise / 100.0),
        DoubleCellValue(r.agreedCapitalReturnPaise / 100.0),
        DoubleCellValue(r.previousDrawingsPaise / 100.0),
        DoubleCellValue(r.previousPayoutsPaise / 100.0),
        DoubleCellValue(r.netPayablePaise / 100.0),
        TextCellValue(r.isApproved ? 'YES' : 'NO'),
      ]);
    }

    // 8. Fair Closing (always include sheet for full 8-sheet workbook audit)
    final closingSheet = excel['Fair Closing'];
    closingSheet.appendRow([TextCellValue('FAIR CLOSING SNAPSHOT AUDIT')]);
    if (closing != null) {
      closingSheet.appendRow([
        TextCellValue('Snapshot ID'),
        TextCellValue(closing.snapshot.id),
      ]);
      closingSheet.appendRow([
        TextCellValue('Closed At'),
        TextCellValue(_dateFormat.format(closing.snapshot.closedAt)),
      ]);
      closingSheet.appendRow([
        TextCellValue('Closed By User'),
        TextCellValue(closing.snapshot.closedByUserId),
      ]);
      closingSheet.appendRow([
        TextCellValue('Reopened Status'),
        TextCellValue(
          closing.snapshot.isReopened ? 'REOPENED' : 'FINAL IMMUTABLE',
        ),
      ]);
      closingSheet.appendRow([]);
      closingSheet.appendRow([
        TextCellValue('Partner Name'),
        TextCellValue('Profit Share (INR)'),
        TextCellValue('Due Reimbursement (INR)'),
        TextCellValue('Due Loan (INR)'),
        TextCellValue('Capital Return (INR)'),
        TextCellValue('Final Net Payable (INR)'),
      ]);
      for (final s in closing.partnerSettlements) {
        closingSheet.appendRow([
          TextCellValue(s.partnerName),
          DoubleCellValue(s.profitSharePaise / 100.0),
          DoubleCellValue(s.outstandingReimbursementPaise / 100.0),
          DoubleCellValue(s.outstandingLoanPaise / 100.0),
          DoubleCellValue(s.capitalReturnedPaise / 100.0),
          DoubleCellValue(s.netPayablePaise / 100.0),
        ]);
      }
    } else {
      closingSheet.appendRow([
        TextCellValue('Fair Status'),
        TextCellValue('OPEN (Not yet formally closed)'),
      ]);
      closingSheet.appendRow([
        TextCellValue('Fair Name'),
        TextCellValue(performance.fair.name),
      ]);
      closingSheet.appendRow([
        TextCellValue('Audit Note'),
        TextCellValue(
          'Complete Fair Closing Wizard in Partner Settlement to lock final snapshot balances.',
        ),
      ]);
    }

    excel.setDefaultSheet('Fair Overview');
    excel.delete('Sheet1');

    final bytes = excel.save();
    return Uint8List.fromList(bytes ?? []);
  }

  // ---------------------------------------------------------------------------
  // 2. COMPREHENSIVE PARTNER WORKBOOK
  // ---------------------------------------------------------------------------
  Future<Uint8List> generatePartnerWorkbook({
    required PartnerFinancialStatementData partnerStatement,
    required PartnerSettlementReportData settlements,
  }) async {
    final excel = Excel.createExcel();

    // 1. Partner Overview
    final overviewSheet = excel['Partner Overview'];
    overviewSheet.appendRow([
      TextCellValue('BOOKFAIR MANAGER — PARTNER EQUITY & FINANCIAL AUDIT'),
    ]);
    overviewSheet.appendRow([
      TextCellValue('Fair Name'),
      TextCellValue(partnerStatement.fair.name),
    ]);
    overviewSheet.appendRow([
      TextCellValue('Location'),
      TextCellValue(partnerStatement.fair.location),
    ]);
    overviewSheet.appendRow([
      TextCellValue('Generated At'),
      TextCellValue(_dateFormat.format(partnerStatement.generatedAt)),
    ]);
    overviewSheet.appendRow([]);
    overviewSheet.appendRow([
      TextCellValue('Partner Name'),
      TextCellValue('Cash Equity (INR)'),
      TextCellValue('Non-Cash Assets (INR)'),
      TextCellValue('Total Equity (INR)'),
      TextCellValue('Capital Return (INR)'),
      TextCellValue('Loan Advances (INR)'),
      TextCellValue('Loan Repaid (INR)'),
      TextCellValue('Outstanding Loan (INR)'),
      TextCellValue('Personal Exp. (INR)'),
      TextCellValue('Reimbursed (INR)'),
      TextCellValue('Due Reimb. (INR)'),
      TextCellValue('Profit Share (INR)'),
      TextCellValue('Drawings (INR)'),
      TextCellValue('Net Balance (INR)'),
    ]);
    for (final r in partnerStatement.rows) {
      overviewSheet.appendRow([
        TextCellValue(r.partnerName),
        DoubleCellValue(r.cashInvestmentPaise / 100.0),
        DoubleCellValue(r.nonCashContributionPaise / 100.0),
        DoubleCellValue(r.totalEquityPaise / 100.0),
        DoubleCellValue(r.capitalReturnPaise / 100.0),
        DoubleCellValue(r.partnerLoanAdvancesPaise / 100.0),
        DoubleCellValue(r.loanRepaymentsReceivedPaise / 100.0),
        DoubleCellValue(r.outstandingLoanDebtPaise / 100.0),
        DoubleCellValue(r.personalExpensesPaidPaise / 100.0),
        DoubleCellValue(r.reimbursementsReceivedPaise / 100.0),
        DoubleCellValue(r.outstandingReimbursementsPaise / 100.0),
        DoubleCellValue(r.profitSharePaise / 100.0),
        DoubleCellValue(r.previousDrawingsPaise / 100.0),
        DoubleCellValue(r.netBalancePaise / 100.0),
      ]);
    }

    // 2. Capital Contributions Sheet
    final capSheet = excel['Capital Contributions'];
    capSheet.appendRow([
      TextCellValue('Partner Name'),
      TextCellValue('Cash Investment (INR)'),
      TextCellValue('Total Equity (INR)'),
    ]);
    for (final r in partnerStatement.rows) {
      capSheet.appendRow([
        TextCellValue(r.partnerName),
        DoubleCellValue(r.cashInvestmentPaise / 100.0),
        DoubleCellValue(r.totalEquityPaise / 100.0),
      ]);
    }

    // 3. Non-Cash Contributions Sheet
    final nonCashSheet = excel['Non-Cash Contributions'];
    nonCashSheet.appendRow([
      TextCellValue('Partner Name'),
      TextCellValue('Asset Valuation (INR)'),
    ]);
    for (final r in partnerStatement.rows) {
      nonCashSheet.appendRow([
        TextCellValue(r.partnerName),
        DoubleCellValue(r.nonCashContributionPaise / 100.0),
      ]);
    }

    // 4. Personal Expenses & Reimbursements
    final reimbSheet = excel['Reimbursements'];
    reimbSheet.appendRow([
      TextCellValue('Partner Name'),
      TextCellValue('Personal Expenses Paid (INR)'),
      TextCellValue('Settled Reimbursements (INR)'),
      TextCellValue('Outstanding Reimbursement Due (INR)'),
    ]);
    for (final r in partnerStatement.rows) {
      reimbSheet.appendRow([
        TextCellValue(r.partnerName),
        DoubleCellValue(r.personalExpensesPaidPaise / 100.0),
        DoubleCellValue(r.reimbursementsReceivedPaise / 100.0),
        DoubleCellValue(r.outstandingReimbursementsPaise / 100.0),
      ]);
    }

    // 5. Loans & Debt
    final loanSheet = excel['Loans & Debt'];
    loanSheet.appendRow([
      TextCellValue('Partner Name'),
      TextCellValue('Loan Advances Given (INR)'),
      TextCellValue('Repayments Received (INR)'),
      TextCellValue('Outstanding Loan Debt (INR)'),
    ]);
    for (final r in partnerStatement.rows) {
      loanSheet.appendRow([
        TextCellValue(r.partnerName),
        DoubleCellValue(r.partnerLoanAdvancesPaise / 100.0),
        DoubleCellValue(r.loanRepaymentsReceivedPaise / 100.0),
        DoubleCellValue(r.outstandingLoanDebtPaise / 100.0),
      ]);
    }

    // 6. Profit / Loss Allocation
    final profitSheet = excel['Profit Loss Allocation'];
    profitSheet.appendRow([
      TextCellValue('Partner Name'),
      TextCellValue('Agreed Share %'),
      TextCellValue('Allocated Profit / Loss (INR)'),
      TextCellValue('Distributed Payout (INR)'),
      TextCellValue('Net Settlement Position (INR)'),
    ]);
    for (final s in settlements.rows) {
      profitSheet.appendRow([
        TextCellValue(s.partnerName),
        DoubleCellValue(s.sharePercentage),
        DoubleCellValue(s.profitOrLossSharePaise / 100.0),
        DoubleCellValue(s.previousPayoutsPaise / 100.0),
        DoubleCellValue(s.netPayablePaise / 100.0),
      ]);
    }

    excel.setDefaultSheet('Partner Overview');
    excel.delete('Sheet1');

    final bytes = excel.save();
    return Uint8List.fromList(bytes ?? []);
  }

  // ---------------------------------------------------------------------------
  // 3. GENERIC SINGLE-REPORT EXCEL GENERATOR
  // ---------------------------------------------------------------------------
  Future<Uint8List> generateSingleReportExcel({
    required String sheetName,
    required List<String> headers,
    required List<List<CellValue>> rows,
  }) async {
    final excel = Excel.createExcel();
    final sheet = excel[sheetName];
    sheet.appendRow(headers.map((h) => TextCellValue(h)).toList());
    for (final row in rows) {
      sheet.appendRow(row);
    }
    excel.setDefaultSheet(sheetName);
    excel.delete('Sheet1');
    final bytes = excel.save();
    return Uint8List.fromList(bytes ?? []);
  }
}
