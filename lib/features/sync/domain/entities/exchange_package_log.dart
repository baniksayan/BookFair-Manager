import 'package:flutter/foundation.dart';

enum ExchangeDirection {
  export,
  import;

  static ExchangeDirection fromString(String? val) {
    if (val?.toLowerCase() == 'import') return ExchangeDirection.import;
    return ExchangeDirection.export;
  }
}

enum ExchangeExportType {
  fullBackup,
  selectedFair,
  incrementalUpdate,
  partnerHandoff;

  static ExchangeExportType fromString(String? val) {
    switch (val?.toLowerCase()) {
      case 'selectedfair':
      case 'selected_fair':
        return ExchangeExportType.selectedFair;
      case 'incrementalupdate':
      case 'incremental_update':
        return ExchangeExportType.incrementalUpdate;
      case 'partnerhandoff':
      case 'partner_handoff':
        return ExchangeExportType.partnerHandoff;
      case 'fullbackup':
      case 'full_backup':
      default:
        return ExchangeExportType.fullBackup;
    }
  }

  String get displayName {
    switch (this) {
      case ExchangeExportType.fullBackup:
        return 'Full Database Backup';
      case ExchangeExportType.selectedFair:
        return 'Selected Fair Package';
      case ExchangeExportType.incrementalUpdate:
        return 'Incremental Delta Package';
      case ExchangeExportType.partnerHandoff:
        return 'Partner Handoff Package';
    }
  }
}

enum ExchangeLogStatus {
  generated,
  previewed,
  applied,
  rejected,
  failed;

  static ExchangeLogStatus fromString(String? val) {
    switch (val?.toLowerCase()) {
      case 'previewed':
        return ExchangeLogStatus.previewed;
      case 'applied':
        return ExchangeLogStatus.applied;
      case 'rejected':
        return ExchangeLogStatus.rejected;
      case 'failed':
        return ExchangeLogStatus.failed;
      case 'generated':
      default:
        return ExchangeLogStatus.generated;
    }
  }
}

/// Audit log record tracking an exported or imported `.bfmshare` package.
@immutable
class ExchangePackageLog {
  const ExchangePackageLog({
    required this.packageId,
    required this.direction,
    required this.exportType,
    this.fairId,
    required this.sourceDeviceId,
    this.targetDeviceId,
    required this.createdAt,
    required this.sha256Checksum,
    required this.recordsCount,
    required this.conflictsCount,
    required this.status,
    required this.summaryJson,
  });

  final String packageId;
  final ExchangeDirection direction;
  final ExchangeExportType exportType;
  final String? fairId;
  final String sourceDeviceId;
  final String? targetDeviceId;
  final DateTime createdAt;
  final String sha256Checksum;
  final int recordsCount;
  final int conflictsCount;
  final ExchangeLogStatus status;
  final String summaryJson;

  ExchangePackageLog copyWith({
    String? packageId,
    ExchangeDirection? direction,
    ExchangeExportType? exportType,
    String? fairId,
    String? sourceDeviceId,
    String? targetDeviceId,
    DateTime? createdAt,
    String? sha256Checksum,
    int? recordsCount,
    int? conflictsCount,
    ExchangeLogStatus? status,
    String? summaryJson,
  }) {
    return ExchangePackageLog(
      packageId: packageId ?? this.packageId,
      direction: direction ?? this.direction,
      exportType: exportType ?? this.exportType,
      fairId: fairId ?? this.fairId,
      sourceDeviceId: sourceDeviceId ?? this.sourceDeviceId,
      targetDeviceId: targetDeviceId ?? this.targetDeviceId,
      createdAt: createdAt ?? this.createdAt,
      sha256Checksum: sha256Checksum ?? this.sha256Checksum,
      recordsCount: recordsCount ?? this.recordsCount,
      conflictsCount: conflictsCount ?? this.conflictsCount,
      status: status ?? this.status,
      summaryJson: summaryJson ?? this.summaryJson,
    );
  }

  Map<String, dynamic> toJson() => {
    'packageId': packageId,
    'direction': direction.name,
    'exportType': exportType.name,
    'fairId': fairId,
    'sourceDeviceId': sourceDeviceId,
    'targetDeviceId': targetDeviceId,
    'createdAt': createdAt.toIso8601String(),
    'sha256Checksum': sha256Checksum,
    'recordsCount': recordsCount,
    'conflictsCount': conflictsCount,
    'status': status.name,
    'summaryJson': summaryJson,
  };

  factory ExchangePackageLog.fromJson(Map<String, dynamic> json) => ExchangePackageLog(
    packageId: json['packageId'] as String? ?? '',
    direction: ExchangeDirection.fromString(json['direction'] as String?),
    exportType: ExchangeExportType.fromString(json['exportType'] as String?),
    fairId: json['fairId'] as String?,
    sourceDeviceId: json['sourceDeviceId'] as String? ?? '',
    targetDeviceId: json['targetDeviceId'] as String?,
    createdAt: json['createdAt'] != null
        ? DateTime.parse(json['createdAt'] as String)
        : DateTime.now(),
    sha256Checksum: json['sha256Checksum'] as String? ?? '',
    recordsCount: json['recordsCount'] as int? ?? 0,
    conflictsCount: json['conflictsCount'] as int? ?? 0,
    status: ExchangeLogStatus.fromString(json['status'] as String?),
    summaryJson: json['summaryJson'] as String? ?? '{}',
  );
}
