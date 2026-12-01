import 'package:flutter/foundation.dart';

enum SettlementPayoutStatus {
  draft,
  approved,
  partiallyPaid,
  settled;

  String get displayName {
    switch (this) {
      case SettlementPayoutStatus.draft:
        return 'Draft Preview';
      case SettlementPayoutStatus.approved:
        return 'Approved';
      case SettlementPayoutStatus.partiallyPaid:
        return 'Partially Paid';
      case SettlementPayoutStatus.settled:
        return 'Fully Settled';
    }
  }

  static SettlementPayoutStatus fromString(String? val) {
    switch (val?.toLowerCase()) {
      case 'approved':
        return SettlementPayoutStatus.approved;
      case 'partiallypaid':
      case 'partially_paid':
        return SettlementPayoutStatus.partiallyPaid;
      case 'settled':
        return SettlementPayoutStatus.settled;
      case 'draft':
      default:
        return SettlementPayoutStatus.draft;
    }
  }
}

/// Domain entity representing an individual partner's comprehensive fair settlement position.
@immutable
class PartnerSettlement {
  const PartnerSettlement({
    required this.id,
    required this.fairId,
    required this.partnerId,
    required this.partnerName,
    required this.settlementDate,
    required this.capitalInvestedPaise,
    required this.nonCashContributionsPaise,
    required this.partnerLoansDisbursedPaise,
    required this.partnerLoansRepaidPaise,
    required this.outstandingLoanPaise,
    required this.personallyPaidExpensesPaise,
    required this.reimbursementsReceivedPaise,
    required this.outstandingReimbursementPaise,
    required this.profitSharePercentage,
    required this.profitSharePaise,
    this.capitalReturnedPaise = 0,
    this.totalDistributedPaise = 0,
    this.previousDrawingsPaise = 0,
    required this.netPayablePaise,
    this.payoutStatus = SettlementPayoutStatus.draft,
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String fairId;
  final String partnerId;
  final String partnerName;
  final DateTime settlementDate;

  // Capital & Loans
  final int capitalInvestedPaise;
  final int nonCashContributionsPaise;
  final int partnerLoansDisbursedPaise;
  final int partnerLoansRepaidPaise;
  final int outstandingLoanPaise;

  // Expenses & Reimbursements
  final int personallyPaidExpensesPaise;
  final int reimbursementsReceivedPaise;
  final int outstandingReimbursementPaise;

  // Profit Allocation
  final double profitSharePercentage;
  final int profitSharePaise;

  // Distribution & Payouts
  final int capitalReturnedPaise;
  final int totalDistributedPaise;
  final int previousDrawingsPaise;
  final int netPayablePaise;

  bool get isNetPayable => netPayablePaise > 0;
  bool get isNetReceivable => netPayablePaise < 0;
  bool get isBalanced => netPayablePaise == 0;

  final SettlementPayoutStatus payoutStatus;
  final String notes;
  final DateTime createdAt;
  final DateTime updatedAt;

  PartnerSettlement copyWith({
    String? id,
    String? fairId,
    String? partnerId,
    String? partnerName,
    DateTime? settlementDate,
    int? capitalInvestedPaise,
    int? nonCashContributionsPaise,
    int? partnerLoansDisbursedPaise,
    int? partnerLoansRepaidPaise,
    int? outstandingLoanPaise,
    int? personallyPaidExpensesPaise,
    int? reimbursementsReceivedPaise,
    int? outstandingReimbursementPaise,
    double? profitSharePercentage,
    int? profitSharePaise,
    int? capitalReturnedPaise,
    int? totalDistributedPaise,
    int? previousDrawingsPaise,
    int? netPayablePaise,
    SettlementPayoutStatus? payoutStatus,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return PartnerSettlement(
      id: id ?? this.id,
      fairId: fairId ?? this.fairId,
      partnerId: partnerId ?? this.partnerId,
      partnerName: partnerName ?? this.partnerName,
      settlementDate: settlementDate ?? this.settlementDate,
      capitalInvestedPaise: capitalInvestedPaise ?? this.capitalInvestedPaise,
      nonCashContributionsPaise:
          nonCashContributionsPaise ?? this.nonCashContributionsPaise,
      partnerLoansDisbursedPaise:
          partnerLoansDisbursedPaise ?? this.partnerLoansDisbursedPaise,
      partnerLoansRepaidPaise:
          partnerLoansRepaidPaise ?? this.partnerLoansRepaidPaise,
      outstandingLoanPaise: outstandingLoanPaise ?? this.outstandingLoanPaise,
      personallyPaidExpensesPaise:
          personallyPaidExpensesPaise ?? this.personallyPaidExpensesPaise,
      reimbursementsReceivedPaise:
          reimbursementsReceivedPaise ?? this.reimbursementsReceivedPaise,
      outstandingReimbursementPaise:
          outstandingReimbursementPaise ?? this.outstandingReimbursementPaise,
      profitSharePercentage:
          profitSharePercentage ?? this.profitSharePercentage,
      profitSharePaise: profitSharePaise ?? this.profitSharePaise,
      capitalReturnedPaise: capitalReturnedPaise ?? this.capitalReturnedPaise,
      totalDistributedPaise:
          totalDistributedPaise ?? this.totalDistributedPaise,
      previousDrawingsPaise:
          previousDrawingsPaise ?? this.previousDrawingsPaise,
      netPayablePaise: netPayablePaise ?? this.netPayablePaise,
      payoutStatus: payoutStatus ?? this.payoutStatus,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
