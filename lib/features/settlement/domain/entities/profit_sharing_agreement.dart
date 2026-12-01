import 'package:flutter/foundation.dart';

import '../../../../core/database/database_exceptions.dart';

enum ProfitSharingMethod {
  equal,
  customPercentage,
  investmentRatio,
  customWeights;

  String get displayName {
    switch (this) {
      case ProfitSharingMethod.equal:
        return 'Equal Split';
      case ProfitSharingMethod.customPercentage:
        return 'Custom Agreed Percentages';
      case ProfitSharingMethod.investmentRatio:
        return 'Investment Ratio';
      case ProfitSharingMethod.customWeights:
        return 'Custom Distribution Weights';
    }
  }

  static ProfitSharingMethod fromString(String? val) {
    switch (val?.toLowerCase()) {
      case 'custompercentage':
      case 'custom_percentage':
        return ProfitSharingMethod.customPercentage;
      case 'investmentratio':
      case 'investment_ratio':
        return ProfitSharingMethod.investmentRatio;
      case 'customweights':
      case 'custom_weights':
        return ProfitSharingMethod.customWeights;
      case 'equal':
      default:
        return ProfitSharingMethod.equal;
    }
  }
}

/// Domain entity representing a formal, auditable profit-sharing agreement for a fair.
@immutable
class ProfitSharingAgreement {
  const ProfitSharingAgreement({
    required this.id,
    required this.fairId,
    required this.method,
    required this.partnerShares,
    this.partnerWeights = const {},
    required this.effectiveDate,
    this.approvedByPartnerIds = const [],
    this.isFinalized = false,
    this.notes = '',
    this.version = 1,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String fairId;
  final ProfitSharingMethod method;

  /// Map of partnerId -> percentage (0.0 to 100.0). Sum must equal 100.0%.
  final Map<String, double> partnerShares;

  /// Optional integer weights for custom weight method
  final Map<String, int> partnerWeights;

  final DateTime effectiveDate;
  final List<String> approvedByPartnerIds;
  final bool isFinalized;
  final String notes;
  final int version;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Validates that partner shares sum to exactly 100% within floating point tolerance.
  void validateInvariants() {
    if (partnerShares.isEmpty) {
      throw const ValidationException(
        'Profit sharing agreement must have at least one participating partner.',
      );
    }

    double totalShare = 0.0;
    for (final entry in partnerShares.entries) {
      if (entry.value < 0.0) {
        throw ValidationException(
          'Partner "${entry.key}" share cannot be negative: ${entry.value}%.',
        );
      }
      totalShare += entry.value;
    }

    if ((totalShare - 100.0).abs() > 0.005) {
      throw ValidationException(
        'Total profit sharing percentages must equal exactly 100.0%. Current total: ${totalShare.toStringAsFixed(2)}%.',
      );
    }
  }

  /// Factory to construct an equal-split agreement among partners.
  factory ProfitSharingAgreement.createEqual({
    required String id,
    required String fairId,
    required List<String> partnerIds,
    required DateTime effectiveDate,
    String notes = 'Equal profit distribution agreement',
  }) {
    if (partnerIds.isEmpty) {
      throw const ValidationException(
        'Cannot create agreement with zero partners.',
      );
    }
    final count = partnerIds.length;
    final basePercentage = double.parse((100.0 / count).toStringAsFixed(4));
    final shares = <String, double>{};
    double cumulative = 0.0;
    for (int i = 0; i < count - 1; i++) {
      shares[partnerIds[i]] = basePercentage;
      cumulative += basePercentage;
    }
    shares[partnerIds.last] = double.parse(
      (100.0 - cumulative).toStringAsFixed(4),
    );

    final agreement = ProfitSharingAgreement(
      id: id,
      fairId: fairId,
      method: ProfitSharingMethod.equal,
      partnerShares: shares,
      effectiveDate: effectiveDate,
      notes: notes,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    agreement.validateInvariants();
    return agreement;
  }

  /// Factory to construct an investment-ratio based agreement.
  factory ProfitSharingAgreement.createByInvestmentRatio({
    required String id,
    required String fairId,
    required Map<String, int> partnerInvestmentsPaise,
    required DateTime effectiveDate,
    String notes = 'Investment ratio profit distribution agreement',
  }) {
    if (partnerInvestmentsPaise.isEmpty) {
      throw const ValidationException(
        'Cannot create agreement with zero partners.',
      );
    }
    final totalCapital = partnerInvestmentsPaise.values.fold<int>(
      0,
      (s, a) => s + a,
    );
    final shares = <String, double>{};

    if (totalCapital <= 0) {
      // Default to equal if no capital contributed
      return ProfitSharingAgreement.createEqual(
        id: id,
        fairId: fairId,
        partnerIds: partnerInvestmentsPaise.keys.toList(),
        effectiveDate: effectiveDate,
        notes: '$notes (Zero capital recorded - defaulted to equal split)',
      );
    }

    final partnerKeys = partnerInvestmentsPaise.keys.toList();
    double cumulative = 0.0;
    for (int i = 0; i < partnerKeys.length - 1; i++) {
      final pid = partnerKeys[i];
      final capital = partnerInvestmentsPaise[pid]!;
      final pct = double.parse(
        ((capital / totalCapital) * 100.0).toStringAsFixed(4),
      );
      shares[pid] = pct;
      cumulative += pct;
    }
    final lastPid = partnerKeys.last;
    shares[lastPid] = double.parse((100.0 - cumulative).toStringAsFixed(4));

    final agreement = ProfitSharingAgreement(
      id: id,
      fairId: fairId,
      method: ProfitSharingMethod.investmentRatio,
      partnerShares: shares,
      effectiveDate: effectiveDate,
      notes: notes,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    agreement.validateInvariants();
    return agreement;
  }

  ProfitSharingAgreement copyWith({
    String? id,
    String? fairId,
    ProfitSharingMethod? method,
    Map<String, double>? partnerShares,
    Map<String, int>? partnerWeights,
    DateTime? effectiveDate,
    List<String>? approvedByPartnerIds,
    bool? isFinalized,
    String? notes,
    int? version,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ProfitSharingAgreement(
      id: id ?? this.id,
      fairId: fairId ?? this.fairId,
      method: method ?? this.method,
      partnerShares: partnerShares ?? this.partnerShares,
      partnerWeights: partnerWeights ?? this.partnerWeights,
      effectiveDate: effectiveDate ?? this.effectiveDate,
      approvedByPartnerIds: approvedByPartnerIds ?? this.approvedByPartnerIds,
      isFinalized: isFinalized ?? this.isFinalized,
      notes: notes ?? this.notes,
      version: version ?? this.version,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
