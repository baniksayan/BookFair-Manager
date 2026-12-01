import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/database/app_database.dart';
import '../../data/models/sync_change_model.dart';
import '../entities/sync_change.dart';
import 'device_identity_service.dart';

abstract class SyncChangeTracker {
  Future<SyncChange> recordChange({
    required String entityType,
    required String entityId,
    required SyncOperationType operationType,
    String? fairId,
    String? idempotencyKey,
    required Map<String, dynamic> payload,
  });

  Future<List<SyncChange>> getChanges({
    String? fairId,
    SyncChangeStatus? status,
    DateTime? since,
  });

  Future<void> markChangesExported(List<String> changeIds);
  Future<void> markChangesAcknowledged(List<String> changeIds);
  String computeCanonicalHash(Map<String, dynamic> data);
}

class SyncChangeTrackerImpl implements SyncChangeTracker {
  SyncChangeTrackerImpl({
    AppDatabase? db,
    DeviceIdentityService? deviceIdentityService,
    Uuid? uuid,
  })  : _db = db ?? const AppDatabase(),
        _deviceIdentityService =
            deviceIdentityService ?? DeviceIdentityServiceImpl(db: db),
        _uuid = uuid ?? const Uuid();

  final AppDatabase _db;
  final DeviceIdentityService _deviceIdentityService;
  final Uuid _uuid;

  @override
  String computeCanonicalHash(Map<String, dynamic> data) {
    // Sort keys alphabetically to create deterministic canonical JSON string
    final sortedKeys = data.keys.toList()..sort();
    final sortedMap = <String, dynamic>{};
    for (final key in sortedKeys) {
      sortedMap[key] = data[key];
    }
    final canonicalString = jsonEncode(sortedMap);
    return sha256.convert(utf8.encode(canonicalString)).toString();
  }

  @override
  Future<SyncChange> recordChange({
    required String entityType,
    required String entityId,
    required SyncOperationType operationType,
    String? fairId,
    String? idempotencyKey,
    required Map<String, dynamic> payload,
  }) async {
    final identity = await _deviceIdentityService.getOrCreateDeviceIdentity();
    final box = _db.syncChanges;
    final nextSeq = box.length + 1;
    final hash = computeCanonicalHash(payload);
    final payloadJson = jsonEncode(payload);

    final change = SyncChange(
      changeId: 'chg_${_uuid.v4()}',
      entityType: entityType,
      entityId: entityId,
      operationType: operationType,
      fairId: fairId,
      originDeviceId: identity.deviceId,
      originSequence: nextSeq,
      timestamp: DateTime.now().toUtc(),
      idempotencyKey: idempotencyKey,
      payloadHash: hash,
      payloadJson: payloadJson,
      status: SyncChangeStatus.committed,
    );

    await box.put(change.changeId, SyncChangeModel.fromEntity(change));
    await box.flush();
    return change;
  }

  @override
  Future<List<SyncChange>> getChanges({
    String? fairId,
    SyncChangeStatus? status,
    DateTime? since,
  }) async {
    final box = _db.syncChanges;
    var list = box.values.map((m) => m.toEntity()).toList();

    if (fairId != null) {
      list = list.where((c) => c.fairId == fairId || c.fairId == null).toList();
    }
    if (status != null) {
      list = list.where((c) => c.status == status).toList();
    }
    if (since != null) {
      list = list.where((c) => c.timestamp.isAfter(since)).toList();
    }

    list.sort((a, b) => a.originSequence.compareTo(b.originSequence));
    return list;
  }

  @override
  Future<void> markChangesExported(List<String> changeIds) async {
    final box = _db.syncChanges;
    for (final id in changeIds) {
      final model = box.get(id);
      if (model != null) {
        final entity = model.toEntity().copyWith(status: SyncChangeStatus.exported);
        await box.put(id, SyncChangeModel.fromEntity(entity));
      }
    }
    await box.flush();
  }

  @override
  Future<void> markChangesAcknowledged(List<String> changeIds) async {
    final box = _db.syncChanges;
    for (final id in changeIds) {
      final model = box.get(id);
      if (model != null) {
        final entity = model.toEntity().copyWith(status: SyncChangeStatus.acknowledged);
        await box.put(id, SyncChangeModel.fromEntity(entity));
      }
    }
    await box.flush();
  }
}
