import 'package:flutter/foundation.dart';

enum SyncOperationType {
  create,
  update,
  append,
  voidOp;

  static SyncOperationType fromString(String? val) {
    switch (val?.toLowerCase()) {
      case 'create':
        return SyncOperationType.create;
      case 'update':
        return SyncOperationType.update;
      case 'append':
        return SyncOperationType.append;
      case 'void':
      case 'voidop':
        return SyncOperationType.voidOp;
      default:
        return SyncOperationType.append;
    }
  }
}

enum SyncChangeStatus {
  committed,
  exported,
  acknowledged;

  static SyncChangeStatus fromString(String? val) {
    switch (val?.toLowerCase()) {
      case 'committed':
        return SyncChangeStatus.committed;
      case 'exported':
        return SyncChangeStatus.exported;
      case 'acknowledged':
        return SyncChangeStatus.acknowledged;
      default:
        return SyncChangeStatus.committed;
    }
  }
}

/// Durable local change entry tracking a record mutation for offline data exchange.
@immutable
class SyncChange {
  const SyncChange({
    required this.changeId,
    required this.entityType,
    required this.entityId,
    required this.operationType,
    this.fairId,
    required this.originDeviceId,
    required this.originSequence,
    required this.timestamp,
    this.idempotencyKey,
    required this.payloadHash,
    required this.payloadJson,
    required this.status,
  });

  final String changeId;
  final String entityType;
  final String entityId;
  final SyncOperationType operationType;
  final String? fairId;
  final String originDeviceId;
  final int originSequence;
  final DateTime timestamp;
  final String? idempotencyKey;
  final String payloadHash;
  final String payloadJson;
  final SyncChangeStatus status;

  SyncChange copyWith({
    String? changeId,
    String? entityType,
    String? entityId,
    SyncOperationType? operationType,
    String? fairId,
    String? originDeviceId,
    int? originSequence,
    DateTime? timestamp,
    String? idempotencyKey,
    String? payloadHash,
    String? payloadJson,
    SyncChangeStatus? status,
  }) {
    return SyncChange(
      changeId: changeId ?? this.changeId,
      entityType: entityType ?? this.entityType,
      entityId: entityId ?? this.entityId,
      operationType: operationType ?? this.operationType,
      fairId: fairId ?? this.fairId,
      originDeviceId: originDeviceId ?? this.originDeviceId,
      originSequence: originSequence ?? this.originSequence,
      timestamp: timestamp ?? this.timestamp,
      idempotencyKey: idempotencyKey ?? this.idempotencyKey,
      payloadHash: payloadHash ?? this.payloadHash,
      payloadJson: payloadJson ?? this.payloadJson,
      status: status ?? this.status,
    );
  }

  Map<String, dynamic> toJson() => {
    'changeId': changeId,
    'entityType': entityType,
    'entityId': entityId,
    'operationType': operationType.name,
    'fairId': fairId,
    'originDeviceId': originDeviceId,
    'originSequence': originSequence,
    'timestamp': timestamp.toIso8601String(),
    'idempotencyKey': idempotencyKey,
    'payloadHash': payloadHash,
    'payloadJson': payloadJson,
    'status': status.name,
  };

  factory SyncChange.fromJson(Map<String, dynamic> json) => SyncChange(
    changeId: json['changeId'] as String? ?? '',
    entityType: json['entityType'] as String? ?? '',
    entityId: json['entityId'] as String? ?? '',
    operationType: SyncOperationType.fromString(json['operationType'] as String?),
    fairId: json['fairId'] as String?,
    originDeviceId: json['originDeviceId'] as String? ?? '',
    originSequence: json['originSequence'] as int? ?? 0,
    timestamp: json['timestamp'] != null
        ? DateTime.parse(json['timestamp'] as String)
        : DateTime.now(),
    idempotencyKey: json['idempotencyKey'] as String?,
    payloadHash: json['payloadHash'] as String? ?? '',
    payloadJson: json['payloadJson'] as String? ?? '{}',
    status: SyncChangeStatus.fromString(json['status'] as String?),
  );
}
