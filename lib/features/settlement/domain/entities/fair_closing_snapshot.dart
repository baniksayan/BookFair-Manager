import 'package:flutter/foundation.dart';

/// Immutable closing snapshot recording all financial metrics, inventory audit numbers,
/// partner settlement positions, and closing approvals at the moment a book fair is closed.
@immutable
class FairClosingSnapshot {
  const FairClosingSnapshot({
    required this.id,
    required this.fairId,
    required this.closedAt,
    required this.closedByUserId,
    required this.fairDetailsJson,
    required this.financialMetricsJson,
    required this.inventoryValuationJson,
    required this.partnerContributionsJson,
    required this.partnerObligationsJson,
    required this.profitSharingAgreementJson,
    required this.partnerSettlementsJson,
    this.approvalsJson = '[]',
    this.unresolvedProvisionalItemsCount = 0,
    this.totalHoldbackPaise = 0,
    this.isReopened = false,
    this.reopenedAt,
    this.reopenedByUserId,
    this.reopeningReason,
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String fairId;
  final DateTime closedAt;
  final String closedByUserId;

  // Serialized snapshots of fair state at closing
  final String fairDetailsJson;
  final String financialMetricsJson;
  final String inventoryValuationJson;
  final String partnerContributionsJson;
  final String partnerObligationsJson;
  final String profitSharingAgreementJson;
  final String partnerSettlementsJson;
  final String approvalsJson;

  // Reserves and holdbacks
  final int unresolvedProvisionalItemsCount;
  final int totalHoldbackPaise;

  // Reopening governance
  final bool isReopened;
  final DateTime? reopenedAt;
  final String? reopenedByUserId;
  final String? reopeningReason;

  final String notes;
  final DateTime createdAt;
  final DateTime updatedAt;

  FairClosingSnapshot copyWith({
    String? id,
    String? fairId,
    DateTime? closedAt,
    String? closedByUserId,
    String? fairDetailsJson,
    String? financialMetricsJson,
    String? inventoryValuationJson,
    String? partnerContributionsJson,
    String? partnerObligationsJson,
    String? profitSharingAgreementJson,
    String? partnerSettlementsJson,
    String? approvalsJson,
    int? unresolvedProvisionalItemsCount,
    int? totalHoldbackPaise,
    bool? isReopened,
    DateTime? reopenedAt,
    String? reopenedByUserId,
    String? reopeningReason,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return FairClosingSnapshot(
      id: id ?? this.id,
      fairId: fairId ?? this.fairId,
      closedAt: closedAt ?? this.closedAt,
      closedByUserId: closedByUserId ?? this.closedByUserId,
      fairDetailsJson: fairDetailsJson ?? this.fairDetailsJson,
      financialMetricsJson: financialMetricsJson ?? this.financialMetricsJson,
      inventoryValuationJson:
          inventoryValuationJson ?? this.inventoryValuationJson,
      partnerContributionsJson:
          partnerContributionsJson ?? this.partnerContributionsJson,
      partnerObligationsJson:
          partnerObligationsJson ?? this.partnerObligationsJson,
      profitSharingAgreementJson:
          profitSharingAgreementJson ?? this.profitSharingAgreementJson,
      partnerSettlementsJson:
          partnerSettlementsJson ?? this.partnerSettlementsJson,
      approvalsJson: approvalsJson ?? this.approvalsJson,
      unresolvedProvisionalItemsCount:
          unresolvedProvisionalItemsCount ??
          this.unresolvedProvisionalItemsCount,
      totalHoldbackPaise: totalHoldbackPaise ?? this.totalHoldbackPaise,
      isReopened: isReopened ?? this.isReopened,
      reopenedAt: reopenedAt ?? this.reopenedAt,
      reopenedByUserId: reopenedByUserId ?? this.reopenedByUserId,
      reopeningReason: reopeningReason ?? this.reopeningReason,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
