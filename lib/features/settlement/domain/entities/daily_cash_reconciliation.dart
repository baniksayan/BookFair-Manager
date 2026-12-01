import 'package:flutter/foundation.dart';

enum CashReconciliationStatus {
  balanced,
  surplus,
  shortage;

  String get displayName {
    switch (this) {
      case CashReconciliationStatus.balanced:
        return 'Balanced';
      case CashReconciliationStatus.surplus:
        return 'Cash Surplus';
      case CashReconciliationStatus.shortage:
        return 'Cash Shortage';
    }
  }

  static CashReconciliationStatus fromString(String? val) {
    switch (val?.toLowerCase()) {
      case 'surplus':
        return CashReconciliationStatus.surplus;
      case 'shortage':
        return CashReconciliationStatus.shortage;
      case 'balanced':
      default:
        return CashReconciliationStatus.balanced;
    }
  }
}

/// Domain entity representing a daily cash drawer & digital collection audit record.
@immutable
class DailyCashReconciliation {
  const DailyCashReconciliation({
    required this.id,
    required this.fairId,
    required this.reconciliationDate,
    required this.openingFloatPaise,
    required this.cashSalesPaise,
    required this.cashRefundsPaise,
    required this.cashExpensesPaise,
    required this.cashPartnerContributionsPaise,
    required this.cashWithdrawalsPaise,
    required this.actualPhysicalCashPaise,
    required this.upiSalesPaise,
    required this.upiSettledPaise,
    required this.reconciledByUserId,
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String fairId;
  final DateTime reconciliationDate;

  // Cash reconciliation fields (all integer paise)
  final int openingFloatPaise;
  final int cashSalesPaise;
  final int cashRefundsPaise;
  final int cashExpensesPaise;
  final int cashPartnerContributionsPaise;
  final int cashWithdrawalsPaise;
  final int actualPhysicalCashPaise;

  // UPI reconciliation fields
  final int upiSalesPaise;
  final int upiSettledPaise;

  final String reconciledByUserId;
  final String notes;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Expected closing cash = Opening Float + Cash Sales - Cash Refunds - Cash Expenses + Cash Contributions - Cash Withdrawals
  int get expectedClosingCashPaise =>
      openingFloatPaise +
      cashSalesPaise -
      cashRefundsPaise -
      cashExpensesPaise +
      cashPartnerContributionsPaise -
      cashWithdrawalsPaise;

  /// Discrepancy = Actual Physical Cash - Expected Cash
  /// Positive = Surplus; Negative = Shortage; Zero = Balanced
  int get discrepancyPaise =>
      actualPhysicalCashPaise - expectedClosingCashPaise;

  /// UPI Discrepancy = UPI Settled - Recorded UPI Sales
  int get upiDiscrepancyPaise => upiSettledPaise - upiSalesPaise;

  bool get isDrawerBalanced => discrepancyPaise == 0;
  bool get isUpiBalanced => upiDiscrepancyPaise == 0;
  bool get isFullyReconciled => isDrawerBalanced && isUpiBalanced;

  CashReconciliationStatus get status {
    if (discrepancyPaise > 0) return CashReconciliationStatus.surplus;
    if (discrepancyPaise < 0) return CashReconciliationStatus.shortage;
    return CashReconciliationStatus.balanced;
  }

  DailyCashReconciliation copyWith({
    String? id,
    String? fairId,
    DateTime? reconciliationDate,
    int? openingFloatPaise,
    int? cashSalesPaise,
    int? cashRefundsPaise,
    int? cashExpensesPaise,
    int? cashPartnerContributionsPaise,
    int? cashWithdrawalsPaise,
    int? actualPhysicalCashPaise,
    int? upiSalesPaise,
    int? upiSettledPaise,
    String? reconciledByUserId,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return DailyCashReconciliation(
      id: id ?? this.id,
      fairId: fairId ?? this.fairId,
      reconciliationDate: reconciliationDate ?? this.reconciliationDate,
      openingFloatPaise: openingFloatPaise ?? this.openingFloatPaise,
      cashSalesPaise: cashSalesPaise ?? this.cashSalesPaise,
      cashRefundsPaise: cashRefundsPaise ?? this.cashRefundsPaise,
      cashExpensesPaise: cashExpensesPaise ?? this.cashExpensesPaise,
      cashPartnerContributionsPaise:
          cashPartnerContributionsPaise ?? this.cashPartnerContributionsPaise,
      cashWithdrawalsPaise: cashWithdrawalsPaise ?? this.cashWithdrawalsPaise,
      actualPhysicalCashPaise:
          actualPhysicalCashPaise ?? this.actualPhysicalCashPaise,
      upiSalesPaise: upiSalesPaise ?? this.upiSalesPaise,
      upiSettledPaise: upiSettledPaise ?? this.upiSettledPaise,
      reconciledByUserId: reconciledByUserId ?? this.reconciledByUserId,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
