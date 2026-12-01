/// Enum defining all supported report types in BookFair Manager.
enum ReportType {
  fairPerformance,
  dailySales,
  inventoryValuation,
  purchaseSupplier,
  expenseLiability,
  partnerFinancialStatement,
  partnerSettlement,
  dailyCashReconciliation,
  fairClosing,
  salesReceipt,
  returnRefundReceipt;

  String get displayName {
    switch (this) {
      case ReportType.fairPerformance:
        return 'Fair Performance Report';
      case ReportType.dailySales:
        return 'Daily Sales Report';
      case ReportType.inventoryValuation:
        return 'Inventory & Stock Valuation Report';
      case ReportType.purchaseSupplier:
        return 'Purchase & Supplier Report';
      case ReportType.expenseLiability:
        return 'Expense & Liability Report';
      case ReportType.partnerFinancialStatement:
        return 'Partner Financial Statement';
      case ReportType.partnerSettlement:
        return 'Partner Settlement Statement';
      case ReportType.dailyCashReconciliation:
        return 'Daily Cash & UPI Reconciliation Report';
      case ReportType.fairClosing:
        return 'Final Fair Closing Report';
      case ReportType.salesReceipt:
        return 'Sales Counter Receipt';
      case ReportType.returnRefundReceipt:
        return 'Customer Return & Refund Receipt';
    }
  }

  String get description {
    switch (this) {
      case ReportType.fairPerformance:
        return 'Complete P&L statement, revenue, COGS, expenses, and profit margins.';
      case ReportType.dailySales:
        return 'Day-by-day sales volume, receipt counts, payment breakdowns, and gross profit.';
      case ReportType.inventoryValuation:
        return 'Catalogue inventory audit, movement tracking, stock valuation, and carry-forward.';
      case ReportType.purchaseSupplier:
        return 'Procurement batches, supplier invoices, payments, and outstanding vendor liabilities.';
      case ReportType.expenseLiability:
        return 'Operational fair expenses, unpaid vendor dues, and partner reimbursement liabilities.';
      case ReportType.partnerFinancialStatement:
        return 'Partner capital, non-cash assets, loan advances, reimbursements, and net balances.';
      case ReportType.partnerSettlement:
        return 'Profit distribution ratios, losses, payout milestones, and closing payouts.';
      case ReportType.dailyCashReconciliation:
        return 'Cash drawer tracking, physical count audit, cash discrepancy, and UPI settlement.';
      case ReportType.fairClosing:
        return 'Frozen immutable fair-closing audit statement and historical governance snapshot.';
      case ReportType.salesReceipt:
        return 'Individual POS customer sales receipt with itemized lines and payment breakdown.';
      case ReportType.returnRefundReceipt:
        return 'Formal customer return credit note and cash/digital refund confirmation.';
    }
  }

  String get category {
    switch (this) {
      case ReportType.fairPerformance:
      case ReportType.dailySales:
      case ReportType.fairClosing:
        return 'Financial & Operational';
      case ReportType.inventoryValuation:
      case ReportType.purchaseSupplier:
        return 'Inventory & Procurement';
      case ReportType.expenseLiability:
      case ReportType.dailyCashReconciliation:
        return 'Expenses & Cashbook';
      case ReportType.partnerFinancialStatement:
      case ReportType.partnerSettlement:
        return 'Partners & Equity';
      case ReportType.salesReceipt:
      case ReportType.returnRefundReceipt:
        return 'Receipts & Proofs';
    }
  }
}
