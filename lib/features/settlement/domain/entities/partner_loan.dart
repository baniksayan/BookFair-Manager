import 'package:flutter/foundation.dart';

enum PartnerLoanStatus {
  active,
  partiallyRepaid,
  repaid,
  forgiven;

  String get displayName {
    switch (this) {
      case PartnerLoanStatus.active:
        return 'Active';
      case PartnerLoanStatus.partiallyRepaid:
        return 'Partially Repaid';
      case PartnerLoanStatus.repaid:
        return 'Fully Repaid';
      case PartnerLoanStatus.forgiven:
        return 'Forgiven / Capitalized';
    }
  }

  static PartnerLoanStatus fromString(String? val) {
    switch (val?.toLowerCase()) {
      case 'partiallyrepaid':
      case 'partially_repaid':
        return PartnerLoanStatus.partiallyRepaid;
      case 'repaid':
        return PartnerLoanStatus.repaid;
      case 'forgiven':
        return PartnerLoanStatus.forgiven;
      case 'active':
      default:
        return PartnerLoanStatus.active;
    }
  }
}

/// Domain entity representing a temporary, repayable debt obligation from a partner to the business.
@immutable
class PartnerLoan {
  const PartnerLoan({
    required this.id,
    required this.fairId,
    required this.partnerId,
    required this.partnerName,
    required this.loanAmountPaise,
    required this.disbursedAmountPaise,
    this.repaidAmountPaise = 0,
    required this.loanDate,
    required this.paymentMethod,
    this.destinationAccountId,
    this.status = PartnerLoanStatus.active,
    this.terms = '',
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String fairId;
  final String partnerId;
  final String partnerName;
  final int loanAmountPaise;
  final int disbursedAmountPaise;
  final int repaidAmountPaise;
  final DateTime loanDate;
  final String paymentMethod;
  final String? destinationAccountId;
  final PartnerLoanStatus status;
  final String terms;
  final String notes;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Remaining unpaid debt owed by the business to the partner
  int get outstandingAmountPaise =>
      (disbursedAmountPaise - repaidAmountPaise).clamp(0, disbursedAmountPaise);

  PartnerLoan copyWith({
    String? id,
    String? fairId,
    String? partnerId,
    String? partnerName,
    int? loanAmountPaise,
    int? disbursedAmountPaise,
    int? repaidAmountPaise,
    DateTime? loanDate,
    String? paymentMethod,
    String? destinationAccountId,
    PartnerLoanStatus? status,
    String? terms,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return PartnerLoan(
      id: id ?? this.id,
      fairId: fairId ?? this.fairId,
      partnerId: partnerId ?? this.partnerId,
      partnerName: partnerName ?? this.partnerName,
      loanAmountPaise: loanAmountPaise ?? this.loanAmountPaise,
      disbursedAmountPaise: disbursedAmountPaise ?? this.disbursedAmountPaise,
      repaidAmountPaise: repaidAmountPaise ?? this.repaidAmountPaise,
      loanDate: loanDate ?? this.loanDate,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      destinationAccountId: destinationAccountId ?? this.destinationAccountId,
      status: status ?? this.status,
      terms: terms ?? this.terms,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
