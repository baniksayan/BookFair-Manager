import 'package:flutter/foundation.dart';

enum SyncConflictType {
  financialContentMismatch,
  concurrentStockDeficit,
  closingSnapshotMismatch,
  mutableConcurrentEdit,
  duplicateSettlementAttempt,
  closedFairMutation;

  static SyncConflictType fromString(String? val) {
    switch (val?.toLowerCase()) {
      case 'concurrentstockdeficit':
      case 'concurrent_stock_deficit':
        return SyncConflictType.concurrentStockDeficit;
      case 'closingsnapshotmismatch':
      case 'closing_snapshot_mismatch':
        return SyncConflictType.closingSnapshotMismatch;
      case 'mutableconcurrentedit':
      case 'mutable_concurrent_edit':
        return SyncConflictType.mutableConcurrentEdit;
      case 'duplicatesettlementattempt':
      case 'duplicate_settlement_attempt':
        return SyncConflictType.duplicateSettlementAttempt;
      case 'closedfairmutation':
      case 'closed_fair_mutation':
        return SyncConflictType.closedFairMutation;
      case 'financialcontentmismatch':
      case 'financial_content_mismatch':
      default:
        return SyncConflictType.financialContentMismatch;
    }
  }

  String get displayName {
    switch (this) {
      case SyncConflictType.financialContentMismatch:
        return 'Financial Record Content Discrepancy';
      case SyncConflictType.concurrentStockDeficit:
        return 'Concurrent Multi-Device Stock Deficit';
      case SyncConflictType.closingSnapshotMismatch:
        return 'Fair Closing Snapshot Discrepancy';
      case SyncConflictType.mutableConcurrentEdit:
        return 'Concurrent Master Data Revision Conflict';
      case SyncConflictType.duplicateSettlementAttempt:
        return 'Duplicate Settlement Payout Attempt';
      case SyncConflictType.closedFairMutation:
        return 'Incoming Mutation on Finalized Closed Fair';
    }
  }
}

enum SyncConflictStatus {
  quarantined,
  resolvedKeepLocal,
  resolvedAcceptIncoming,
  resolvedMerged,
  authorizedOverride;

  static SyncConflictStatus fromString(String? val) {
    switch (val?.toLowerCase()) {
      case 'resolvedkeeplocal':
      case 'resolved_keep_local':
        return SyncConflictStatus.resolvedKeepLocal;
      case 'resolvedacceptincoming':
      case 'resolved_accept_incoming':
        return SyncConflictStatus.resolvedAcceptIncoming;
      case 'resolvedmerged':
      case 'resolved_merged':
        return SyncConflictStatus.resolvedMerged;
      case 'authorizedoverride':
      case 'authorized_override':
        return SyncConflictStatus.authorizedOverride;
      case 'quarantined':
      default:
        return SyncConflictStatus.quarantined;
    }
  }
}

/// Represents a quarantined collision or discrepancy between local and incoming sync data.
@immutable
class SyncConflict {
  const SyncConflict({
    required this.conflictId,
    required this.packageId,
    required this.entityType,
    required this.entityId,
    required this.conflictType,
    this.fairId,
    required this.sourceDeviceId,
    required this.localValueJson,
    required this.incomingValueJson,
    required this.status,
    required this.detectedAt,
    this.resolvedAt,
    this.resolvedBy,
    this.resolutionNotes,
  });

  final String conflictId;
  final String packageId;
  final String entityType;
  final String entityId;
  final SyncConflictType conflictType;
  final String? fairId;
  final String sourceDeviceId;
  final String localValueJson;
  final String incomingValueJson;
  final SyncConflictStatus status;
  final DateTime detectedAt;
  final DateTime? resolvedAt;
  final String? resolvedBy;
  final String? resolutionNotes;

  SyncConflict copyWith({
    String? conflictId,
    String? packageId,
    String? entityType,
    String? entityId,
    SyncConflictType? conflictType,
    String? fairId,
    String? sourceDeviceId,
    String? localValueJson,
    String? incomingValueJson,
    SyncConflictStatus? status,
    DateTime? detectedAt,
    DateTime? resolvedAt,
    String? resolvedBy,
    String? resolutionNotes,
  }) {
    return SyncConflict(
      conflictId: conflictId ?? this.conflictId,
      packageId: packageId ?? this.packageId,
      entityType: entityType ?? this.entityType,
      entityId: entityId ?? this.entityId,
      conflictType: conflictType ?? this.conflictType,
      fairId: fairId ?? this.fairId,
      sourceDeviceId: sourceDeviceId ?? this.sourceDeviceId,
      localValueJson: localValueJson ?? this.localValueJson,
      incomingValueJson: incomingValueJson ?? this.incomingValueJson,
      status: status ?? this.status,
      detectedAt: detectedAt ?? this.detectedAt,
      resolvedAt: resolvedAt ?? this.resolvedAt,
      resolvedBy: resolvedBy ?? this.resolvedBy,
      resolutionNotes: resolutionNotes ?? this.resolutionNotes,
    );
  }

  Map<String, dynamic> toJson() => {
    'conflictId': conflictId,
    'packageId': packageId,
    'entityType': entityType,
    'entityId': entityId,
    'conflictType': conflictType.name,
    'fairId': fairId,
    'sourceDeviceId': sourceDeviceId,
    'localValueJson': localValueJson,
    'incomingValueJson': incomingValueJson,
    'status': status.name,
    'detectedAt': detectedAt.toIso8601String(),
    'resolvedAt': resolvedAt?.toIso8601String(),
    'resolvedBy': resolvedBy,
    'resolutionNotes': resolutionNotes,
  };

  factory SyncConflict.fromJson(Map<String, dynamic> json) => SyncConflict(
    conflictId: json['conflictId'] as String? ?? '',
    packageId: json['packageId'] as String? ?? '',
    entityType: json['entityType'] as String? ?? '',
    entityId: json['entityId'] as String? ?? '',
    conflictType: SyncConflictType.fromString(json['conflictType'] as String?),
    fairId: json['fairId'] as String?,
    sourceDeviceId: json['sourceDeviceId'] as String? ?? '',
    localValueJson: json['localValueJson'] as String? ?? '{}',
    incomingValueJson: json['incomingValueJson'] as String? ?? '{}',
    status: SyncConflictStatus.fromString(json['status'] as String?),
    detectedAt: json['detectedAt'] != null
        ? DateTime.parse(json['detectedAt'] as String)
        : DateTime.now(),
    resolvedAt: json['resolvedAt'] != null
        ? DateTime.parse(json['resolvedAt'] as String)
        : null,
    resolvedBy: json['resolvedBy'] as String?,
    resolutionNotes: json['resolutionNotes'] as String?,
  );
}
