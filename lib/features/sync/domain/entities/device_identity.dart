import 'package:flutter/foundation.dart';

/// Unique hardware/installation identity of this BookFair Manager client.
@immutable
class DeviceIdentity {
  const DeviceIdentity({
    required this.deviceId,
    required this.deviceName,
    required this.appVersion,
    required this.schemaVersion,
    required this.firstRegisteredAt,
    required this.lastActiveAt,
  });

  final String deviceId;
  final String deviceName;
  final String appVersion;
  final int schemaVersion;
  final DateTime firstRegisteredAt;
  final DateTime lastActiveAt;

  DeviceIdentity copyWith({
    String? deviceId,
    String? deviceName,
    String? appVersion,
    int? schemaVersion,
    DateTime? firstRegisteredAt,
    DateTime? lastActiveAt,
  }) {
    return DeviceIdentity(
      deviceId: deviceId ?? this.deviceId,
      deviceName: deviceName ?? this.deviceName,
      appVersion: appVersion ?? this.appVersion,
      schemaVersion: schemaVersion ?? this.schemaVersion,
      firstRegisteredAt: firstRegisteredAt ?? this.firstRegisteredAt,
      lastActiveAt: lastActiveAt ?? this.lastActiveAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'deviceId': deviceId,
    'deviceName': deviceName,
    'appVersion': appVersion,
    'schemaVersion': schemaVersion,
    'firstRegisteredAt': firstRegisteredAt.toIso8601String(),
    'lastActiveAt': lastActiveAt.toIso8601String(),
  };

  factory DeviceIdentity.fromJson(Map<String, dynamic> json) => DeviceIdentity(
    deviceId: json['deviceId'] as String? ?? '',
    deviceName: json['deviceName'] as String? ?? 'BookFair Counter Device',
    appVersion: json['appVersion'] as String? ?? '1.0.0',
    schemaVersion: json['schemaVersion'] as int? ?? 8,
    firstRegisteredAt: json['firstRegisteredAt'] != null
        ? DateTime.parse(json['firstRegisteredAt'] as String)
        : DateTime.now(),
    lastActiveAt: json['lastActiveAt'] != null
        ? DateTime.parse(json['lastActiveAt'] as String)
        : DateTime.now(),
  );
}
