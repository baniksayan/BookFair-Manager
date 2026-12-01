import 'package:hive/hive.dart';

import '../../../../core/database/database_constants.dart';
import '../../domain/entities/sync_change.dart';

/// Hive database model for [SyncChange].
class SyncChangeModel extends HiveObject {
  SyncChangeModel({
    required this.changeId,
    required this.entityType,
    required this.entityId,
    required this.operationType,
    this.fairId,
    required this.originDeviceId,
    required this.originSequence,
    required this.timestampEpoch,
    this.idempotencyKey,
    required this.payloadHash,
    required this.payloadJson,
    required this.status,
  });

  factory SyncChangeModel.fromEntity(SyncChange entity) {
    return SyncChangeModel(
      changeId: entity.changeId,
      entityType: entity.entityType,
      entityId: entity.entityId,
      operationType: entity.operationType.name,
      fairId: entity.fairId,
      originDeviceId: entity.originDeviceId,
      originSequence: entity.originSequence,
      timestampEpoch: entity.timestamp.millisecondsSinceEpoch,
      idempotencyKey: entity.idempotencyKey,
      payloadHash: entity.payloadHash,
      payloadJson: entity.payloadJson,
      status: entity.status.name,
    );
  }

  final String changeId;
  final String entityType;
  final String entityId;
  final String operationType;
  final String? fairId;
  final String originDeviceId;
  final int originSequence;
  final int timestampEpoch;
  final String? idempotencyKey;
  final String payloadHash;
  final String payloadJson;
  final String status;

  SyncChange toEntity() {
    return SyncChange(
      changeId: changeId,
      entityType: entityType,
      entityId: entityId,
      operationType: SyncOperationType.fromString(operationType),
      fairId: fairId,
      originDeviceId: originDeviceId,
      originSequence: originSequence,
      timestamp: DateTime.fromMillisecondsSinceEpoch(timestampEpoch),
      idempotencyKey: idempotencyKey,
      payloadHash: payloadHash,
      payloadJson: payloadJson,
      status: SyncChangeStatus.fromString(status),
    );
  }
}

/// Binary serializer and deserializer for [SyncChangeModel].
class SyncChangeAdapter extends TypeAdapter<SyncChangeModel> {
  @override
  final int typeId = DatabaseConstants.syncChangeTypeId;

  @override
  SyncChangeModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return SyncChangeModel(
      changeId: fields[0] as String,
      entityType: fields[1] as String,
      entityId: fields[2] as String,
      operationType: fields[3] as String,
      fairId: fields[4] as String?,
      originDeviceId: fields[5] as String,
      originSequence: fields[6] as int,
      timestampEpoch: fields[7] as int,
      idempotencyKey: fields[8] as String?,
      payloadHash: fields[9] as String,
      payloadJson: fields[10] as String,
      status: fields[11] as String,
    );
  }

  @override
  void write(BinaryWriter writer, SyncChangeModel obj) {
    writer
      ..writeByte(12)
      ..writeByte(0)
      ..write(obj.changeId)
      ..writeByte(1)
      ..write(obj.entityType)
      ..writeByte(2)
      ..write(obj.entityId)
      ..writeByte(3)
      ..write(obj.operationType)
      ..writeByte(4)
      ..write(obj.fairId)
      ..writeByte(5)
      ..write(obj.originDeviceId)
      ..writeByte(6)
      ..write(obj.originSequence)
      ..writeByte(7)
      ..write(obj.timestampEpoch)
      ..writeByte(8)
      ..write(obj.idempotencyKey)
      ..writeByte(9)
      ..write(obj.payloadHash)
      ..writeByte(10)
      ..write(obj.payloadJson)
      ..writeByte(11)
      ..write(obj.status);
  }
}
