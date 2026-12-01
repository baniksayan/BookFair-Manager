import 'package:intl/intl.dart';

import '../../domain/models/report_data_models.dart';

/// Service generating standard-compliant, RFC-4180 CSV exports with UTF-8 BOM encoding.
/// Properly escapes quotation marks, commas, and multiline descriptions.
class CsvExportService {
  const CsvExportService({this.includeBom = true});

  final bool includeBom;

  static final DateFormat _dateFormat = DateFormat('yyyy-MM-dd HH:mm:ss');
  static final DateFormat _dateOnlyFormat = DateFormat('yyyy-MM-dd');

  // UTF-8 Byte Order Mark (BOM) ensuring automatic column parsing in Excel/Numbers
  static const String _utf8Bom = '\uFEFF';

  String _formatRow(List<dynamic> cells) {
    return cells
        .map((cell) {
          if (cell == null) return '';
          final str = cell.toString();
          if (str.contains(',') ||
              str.contains('"') ||
              str.contains('\n') ||
              str.contains('\r')) {
            return '"${str.replaceAll('"', '""')}"';
          }
          return str;
        })
        .join(',');
  }

  String _buildCsv(List<String> headers, List<List<dynamic>> rows) {
    final buffer = StringBuffer();
    if (includeBom) buffer.write(_utf8Bom);
    buffer.writeln(_formatRow(headers));
    for (final row in rows) {
      buffer.writeln(_formatRow(row));
    }
    return buffer.toString();
  }

  // 0. Fair Performance Summary CSV
  String exportFairPerformanceCsv(FairPerformanceReportData data) {
    final headers = ['Metric', 'Amount_INR'];
    final rows = [
      ['Fair Name', data.fair.name],
      ['Gross POS Sales', (data.grossSalesPaise / 100.0).toStringAsFixed(2)],
      [
        'Discounts Given',
        (data.totalDiscountsPaise / 100.0).toStringAsFixed(2),
      ],
      ['Customer Refunds', (data.refundsPaise / 100.0).toStringAsFixed(2)],
      [
        'Net Sales Revenue',
        (data.netSalesRevenuePaise / 100.0).toStringAsFixed(2),
      ],
      ['COGS', (data.cogsPaise / 100.0).toStringAsFixed(2)],
      [
        'Gross Operating Profit',
        (data.grossProfitPaise / 100.0).toStringAsFixed(2),
      ],
      [
        'Operating Expenses',
        (data.operatingExpensesPaise / 100.0).toStringAsFixed(2),
      ],
      [
        'Operating Net Profit',
        (data.netProfitPaise / 100.0).toStringAsFixed(2),
      ],
      [
        'Provisional Holdback',
        (data.totalHoldbackPaise / 100.0).toStringAsFixed(2),
      ],
      [
        'Distributable Profit',
        (data.distributableProfitPaise / 100.0).toStringAsFixed(2),
      ],
      [
        'Remaining Inventory Valuation',
        (data.remainingInventoryValuationPaise / 100.0).toStringAsFixed(2),
      ],
    ];
    return _buildCsv(headers, rows);
  }

  // 1. Sales CSV
  String exportDailySalesCsv(DailySalesReportData data) {
    final headers = [
      'Date',
      'Receipts_Count',
      'Copies_Sold',
      'Gross_Sales_INR',
      'Discounts_INR',
      'Refunds_INR',
      'Net_Sales_INR',
      'Cash_INR',
      'UPI_INR',
      'Other_INR',
      'Gross_Profit_INR',
    ];
    final rows = data.rows
        .map(
          (r) => [
            _dateOnlyFormat.format(r.date),
            r.receiptCount,
            r.totalQuantitySold,
            (r.grossSalesPaise / 100.0).toStringAsFixed(2),
            (r.discountsPaise / 100.0).toStringAsFixed(2),
            (r.refundsPaise / 100.0).toStringAsFixed(2),
            (r.netSalesPaise / 100.0).toStringAsFixed(2),
            (r.cashCollectionsPaise / 100.0).toStringAsFixed(2),
            (r.upiCollectionsPaise / 100.0).toStringAsFixed(2),
            (r.otherCollectionsPaise / 100.0).toStringAsFixed(2),
            (r.grossProfitPaise / 100.0).toStringAsFixed(2),
          ],
        )
        .toList();
    return _buildCsv(headers, rows);
  }

  // 2. Inventory CSV
  String exportInventoryCsv(InventoryValuationReportData data) {
    final headers = [
      'Book_ID',
      'Title',
      'Author',
      'ISBN',
      'Condition',
      'Opening_Stock',
      'Purchases',
      'Contributions',
      'Transfers_In',
      'Sales',
      'Returns',
      'Damaged_Lost',
      'Transfers_Out',
      'Available_Stock',
      'Unit_Cost_INR',
      'Total_Valuation_INR',
    ];
    final rows = data.rows
        .map(
          (r) => [
            r.bookId,
            r.title,
            r.author,
            r.isbn,
            r.condition,
            r.openingStock,
            r.purchases,
            r.contributions,
            r.transfersIn,
            r.sales,
            r.returns,
            r.damaged,
            r.transfersOut,
            r.availableStock,
            (r.unitCostPaise / 100.0).toStringAsFixed(2),
            (r.totalValuationPaise / 100.0).toStringAsFixed(2),
          ],
        )
        .toList();
    return _buildCsv(headers, rows);
  }

  // 3. Purchases CSV
  String exportPurchasesCsv(PurchaseSupplierReportData data) {
    final headers = [
      'Batch_ID',
      'Invoice_Number',
      'Supplier_Name',
      'Purchase_Date',
      'Total_Quantity',
      'Total_Value_INR',
      'Paid_Amount_INR',
      'Outstanding_INR',
      'Payment_Status',
      'Sample_Titles',
    ];
    final rows = data.rows
        .map(
          (r) => [
            r.batchId,
            r.invoiceNumber,
            r.supplierName,
            _dateOnlyFormat.format(r.purchaseDate),
            r.totalQuantity,
            (r.totalPurchaseValuePaise / 100.0).toStringAsFixed(2),
            (r.paidAmountPaise / 100.0).toStringAsFixed(2),
            (r.outstandingBalancePaise / 100.0).toStringAsFixed(2),
            r.paymentStatus,
            r.titlesSummary,
          ],
        )
        .toList();
    return _buildCsv(headers, rows);
  }

  // 4. Expenses CSV
  String exportExpensesCsv(ExpenseLiabilityReportData data) {
    final headers = [
      'Expense_ID',
      'Title',
      'Category',
      'Expense_Date',
      'Vendor_Or_Partner',
      'Incurred_Amount_INR',
      'Paid_Amount_INR',
      'Outstanding_Payable_INR',
      'Payment_Source',
      'Is_Partner_Paid',
      'Is_Reimbursed',
    ];
    final rows = data.rows
        .map(
          (r) => [
            r.expenseId,
            r.title,
            r.categoryName,
            _dateOnlyFormat.format(r.expenseDate),
            r.vendorOrPartner,
            (r.amountPaise / 100.0).toStringAsFixed(2),
            (r.paidAmountPaise / 100.0).toStringAsFixed(2),
            (r.outstandingPaise / 100.0).toStringAsFixed(2),
            r.paymentSource,
            r.isPaidByPartner ? 'TRUE' : 'FALSE',
            r.isReimbursed ? 'TRUE' : 'FALSE',
          ],
        )
        .toList();
    return _buildCsv(headers, rows);
  }

  // 5. Partner Financial Statements CSV
  String exportPartnerFinancialStatementCsv(
    PartnerFinancialStatementData data,
  ) {
    final headers = [
      'Partner_ID',
      'Partner_Name',
      'Cash_Investment_INR',
      'Non_Cash_Contribution_INR',
      'Total_Equity_INR',
      'Capital_Return_INR',
      'Loan_Advances_INR',
      'Loan_Repaid_INR',
      'Outstanding_Loan_INR',
      'Personal_Expenses_INR',
      'Reimbursements_Received_INR',
      'Outstanding_Reimbursement_INR',
      'Profit_Share_INR',
      'Profit_Distributed_INR',
      'Previous_Drawings_INR',
      'Net_Balance_INR',
    ];
    final rows = data.rows
        .map(
          (r) => [
            r.partnerId,
            r.partnerName,
            (r.cashInvestmentPaise / 100.0).toStringAsFixed(2),
            (r.nonCashContributionPaise / 100.0).toStringAsFixed(2),
            (r.totalEquityPaise / 100.0).toStringAsFixed(2),
            (r.capitalReturnPaise / 100.0).toStringAsFixed(2),
            (r.partnerLoanAdvancesPaise / 100.0).toStringAsFixed(2),
            (r.loanRepaymentsReceivedPaise / 100.0).toStringAsFixed(2),
            (r.outstandingLoanDebtPaise / 100.0).toStringAsFixed(2),
            (r.personalExpensesPaidPaise / 100.0).toStringAsFixed(2),
            (r.reimbursementsReceivedPaise / 100.0).toStringAsFixed(2),
            (r.outstandingReimbursementsPaise / 100.0).toStringAsFixed(2),
            (r.profitSharePaise / 100.0).toStringAsFixed(2),
            (r.profitAlreadyDistributedPaise / 100.0).toStringAsFixed(2),
            (r.previousDrawingsPaise / 100.0).toStringAsFixed(2),
            (r.netBalancePaise / 100.0).toStringAsFixed(2),
          ],
        )
        .toList();
    return _buildCsv(headers, rows);
  }

  // 6. Partner Settlements CSV
  String exportPartnerSettlementsCsv(PartnerSettlementReportData data) {
    final headers = [
      'Partner_ID',
      'Partner_Name',
      'Share_Percentage',
      'Profit_Or_Loss_Share_INR',
      'Outstanding_Reimbursement_INR',
      'Outstanding_Loan_INR',
      'Agreed_Capital_Return_INR',
      'Previous_Drawings_INR',
      'Previous_Payouts_INR',
      'Net_Payable_INR',
      'Is_Approved',
    ];
    final rows = data.rows
        .map(
          (r) => [
            r.partnerId,
            r.partnerName,
            r.sharePercentage.toStringAsFixed(2),
            (r.profitOrLossSharePaise / 100.0).toStringAsFixed(2),
            (r.outstandingReimbursementsPaise / 100.0).toStringAsFixed(2),
            (r.outstandingLoanPaise / 100.0).toStringAsFixed(2),
            (r.agreedCapitalReturnPaise / 100.0).toStringAsFixed(2),
            (r.previousDrawingsPaise / 100.0).toStringAsFixed(2),
            (r.previousPayoutsPaise / 100.0).toStringAsFixed(2),
            (r.netPayablePaise / 100.0).toStringAsFixed(2),
            r.isApproved ? 'TRUE' : 'FALSE',
          ],
        )
        .toList();
    return _buildCsv(headers, rows);
  }

  // 7. Cash Reconciliation CSV
  String exportDailyCashReconciliationCsv(
    DailyCashReconciliationReportData data,
  ) {
    final headers = [
      'Reconciliation_ID',
      'Date',
      'Opening_Float_INR',
      'Cash_Sales_INR',
      'Cash_Refunds_INR',
      'Cash_Expenses_INR',
      'Partner_Contributions_INR',
      'Withdrawals_INR',
      'Expected_Closing_Cash_INR',
      'Actual_Physical_Cash_INR',
      'Cash_Discrepancy_INR',
      'UPI_Sales_INR',
      'UPI_Settled_INR',
      'UPI_Discrepancy_INR',
      'Reconciled_By_User',
    ];
    final rows = data.rows
        .map(
          (r) => [
            r.reconciliationId,
            _dateOnlyFormat.format(r.date),
            (r.openingFloatPaise / 100.0).toStringAsFixed(2),
            (r.cashSalesPaise / 100.0).toStringAsFixed(2),
            (r.cashRefundsPaise / 100.0).toStringAsFixed(2),
            (r.cashExpensesPaise / 100.0).toStringAsFixed(2),
            (r.partnerContributionsPaise / 100.0).toStringAsFixed(2),
            (r.withdrawalsPaise / 100.0).toStringAsFixed(2),
            (r.expectedClosingCashPaise / 100.0).toStringAsFixed(2),
            (r.actualPhysicalCashPaise / 100.0).toStringAsFixed(2),
            (r.cashDiscrepancyPaise / 100.0).toStringAsFixed(2),
            (r.upiSalesPaise / 100.0).toStringAsFixed(2),
            (r.upiSettledPaise / 100.0).toStringAsFixed(2),
            (r.upiDiscrepancyPaise / 100.0).toStringAsFixed(2),
            r.reconciledByUserId,
          ],
        )
        .toList();
    return _buildCsv(headers, rows);
  }

  // 8. Fair Closing CSV
  String exportFairClosingCsv(FairClosingReportData data) {
    final headers = [
      'Fair_ID',
      'Fair_Name',
      'Snapshot_ID',
      'Closed_At',
      'Closed_By_User',
      'Is_Reopened',
      'Partner_Name',
      'Profit_Share_INR',
      'Outstanding_Reimbursement_INR',
      'Outstanding_Loan_INR',
      'Capital_Return_INR',
      'Final_Net_Payable_INR',
    ];
    final rows = data.partnerSettlements
        .map(
          (s) => [
            data.fair.id,
            data.fair.name,
            data.snapshot.id,
            _dateFormat.format(data.snapshot.closedAt),
            data.snapshot.closedByUserId,
            data.snapshot.isReopened ? 'TRUE' : 'FALSE',
            s.partnerName,
            (s.profitSharePaise / 100.0).toStringAsFixed(2),
            (s.outstandingReimbursementPaise / 100.0).toStringAsFixed(2),
            (s.outstandingLoanPaise / 100.0).toStringAsFixed(2),
            (s.capitalReturnedPaise / 100.0).toStringAsFixed(2),
            (s.netPayablePaise / 100.0).toStringAsFixed(2),
          ],
        )
        .toList();
    return _buildCsv(headers, rows);
  }
}
