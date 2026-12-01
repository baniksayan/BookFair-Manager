import 'package:flutter/foundation.dart';

import '../entities/exchange_package_log.dart';

/// Manifest metadata stored inside `manifest.json` for every `.bfmshare` package.
@immutable
class ExchangeManifest {
  const ExchangeManifest({
    required this.packageId,
    this.packageFormatVersion = 1,
    required this.sourceAppVersion,
    required this.sourceSchemaVersion,
    required this.sourceDeviceId,
    required this.sourceDeviceName,
    required this.exportTimestampUtc,
    required this.exportType,
    required this.includedFairIds,
    required this.includedEntityTypes,
    required this.recordCounts,
    this.attachmentCount = 0,
    this.parentPackageId,
    this.sinceTimestampUtc,
    required this.fileChecksums,
  });

  final String packageId;
  final int packageFormatVersion;
  final String sourceAppVersion;
  final int sourceSchemaVersion;
  final String sourceDeviceId;
  final String sourceDeviceName;
  final DateTime exportTimestampUtc;
  final ExchangeExportType exportType;
  final List<String> includedFairIds;
  final List<String> includedEntityTypes;
  final Map<String, int> recordCounts;
  final int attachmentCount;
  final String? parentPackageId;
  final DateTime? sinceTimestampUtc;
  final Map<String, String> fileChecksums;

  Map<String, dynamic> toJson() => {
    'packageId': packageId,
    'packageFormatVersion': packageFormatVersion,
    'sourceAppVersion': sourceAppVersion,
    'sourceSchemaVersion': sourceSchemaVersion,
    'sourceDeviceId': sourceDeviceId,
    'sourceDeviceName': sourceDeviceName,
    'exportTimestampUtc': exportTimestampUtc.toIso8601String(),
    'exportType': exportType.name,
    'includedFairIds': includedFairIds,
    'includedEntityTypes': includedEntityTypes,
    'recordCounts': recordCounts,
    'attachmentCount': attachmentCount,
    'parentPackageId': parentPackageId,
    'sinceTimestampUtc': sinceTimestampUtc?.toIso8601String(),
    'fileChecksums': fileChecksums,
  };

  factory ExchangeManifest.fromJson(Map<String, dynamic> json) => ExchangeManifest(
    packageId: json['packageId'] as String? ?? '',
    packageFormatVersion: json['packageFormatVersion'] as int? ?? 1,
    sourceAppVersion: json['sourceAppVersion'] as String? ?? '1.0.0',
    sourceSchemaVersion: json['sourceSchemaVersion'] as int? ?? 8,
    sourceDeviceId: json['sourceDeviceId'] as String? ?? '',
    sourceDeviceName: json['sourceDeviceName'] as String? ?? 'Counter Device',
    exportTimestampUtc: json['exportTimestampUtc'] != null
        ? DateTime.parse(json['exportTimestampUtc'] as String)
        : DateTime.now().toUtc(),
    exportType: ExchangeExportType.fromString(json['exportType'] as String?),
    includedFairIds: List<String>.from(json['includedFairIds'] as List? ?? []),
    includedEntityTypes: List<String>.from(json['includedEntityTypes'] as List? ?? []),
    recordCounts: Map<String, int>.from(json['recordCounts'] as Map? ?? {}),
    attachmentCount: json['attachmentCount'] as int? ?? 0,
    parentPackageId: json['parentPackageId'] as String?,
    sinceTimestampUtc: json['sinceTimestampUtc'] != null
        ? DateTime.parse(json['sinceTimestampUtc'] as String)
        : null,
    fileChecksums: Map<String, String>.from(json['fileChecksums'] as Map? ?? {}),
  );
}
