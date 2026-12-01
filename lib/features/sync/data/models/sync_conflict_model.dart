import 'package:hive/hive.dart';

import '../../../../core/database/database_constants.dart';
import '../../domain/entities/sync_conflict.dart';

/// Hive database model for [SyncConflict].
class SyncConflictModel extends HiveObject {
  SyncConflictModel({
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
    required this.detectedAtEpoch,
    this.resolvedAtEpoch,
    this.resolvedBy,
    this.resolutionNotes,
  });

  factory SyncConflictModel.fromEntity(SyncConflict entity) {
    return SyncConflictModel(
      conflictId: entity.conflictId,
      packageId: entity.packageId,
      entityType: entity.entityType,
      entityId: entity.entityId,
      conflictType: entity.conflictType.name,
      fairId: entity.fairId,
      sourceDeviceId: entity.sourceDeviceId,
      localValueJson: entity.localValueJson,
      incomingValueJson: entity.incomingValueJson,
      status: entity.status.name,
      detectedAtEpoch: entity.detectedAt.millisecondsSinceEpoch,
      resolvedAtEpoch: entity.resolvedAt?.millisecondsSinceEpoch,
      resolvedBy: entity.resolvedBy,
      resolutionNotes: entity.resolutionNotes,
    );
  }

  final String conflictId;
  final String packageId;
  final String entityType;
  final String entityId;
  final String conflictType;
  final String? fairId;
  final String sourceDeviceId;
  final String localValueJson;
  final String incomingValueJson;
  final String status;
  final int detectedAtEpoch;
  final int? resolvedAtEpoch;
  final String? resolvedBy;
  final String? resolutionNotes;

  SyncConflict toEntity() {
    return SyncConflict(
      conflictId: conflictId,
      packageId: packageId,
      entityType: entityType,
      entityId: entityId,
      conflictType: SyncConflictType.fromString(conflictType),
      fairId: fairId,
      sourceDeviceId: sourceDeviceId,
      localValueJson: localValueJson,
      incomingValueJson: incomingValueJson,
      status: SyncConflictStatus.fromString(status),
      detectedAt: DateTime.fromMillisecondsSinceEpoch(detectedAtEpoch),
      resolvedAt: resolvedAtEpoch != null
          ? DateTime.fromMillisecondsSinceEpoch(resolvedAtEpoch!)
          : null,
      resolvedBy: resolvedBy,
      resolutionNotes: resolutionNotes,
    );
  }
}

/// Binary serializer and deserializer for [SyncConflictModel].
class SyncConflictAdapter extends TypeAdapter<SyncConflictModel> {
  @override
  final int typeId = DatabaseConstants.syncConflictTypeId;

  @override
  SyncConflictModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return SyncConflictModel(
      conflictId: fields[0] as String,
      packageId: fields[1] as String,
      entityType: fields[2] as String,
      entityId: fields[3] as String,
      conflictType: fields[4] as String,
      fairId: fields[5] as String?,
      sourceDeviceId: fields[6] as String,
      localValueJson: fields[7] as String,
      incomingValueJson: fields[8] as String,
      status: fields[9] as String,
      detectedAtEpoch: fields[10] as int,
      resolvedAtEpoch: fields[11] as int?,
      resolvedBy: fields[12] as String?,
      resolutionNotes: fields[13] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, SyncConflictModel obj) {
    writer
      ..writeByte(14)
      ..writeByte(0)
      ..write(obj.conflictId)
      ..writeByte(1)
      ..write(obj.packageId)
      ..writeByte(2)
      ..write(obj.entityType)
      ..writeByte(3)
      ..write(obj.entityId)
      ..writeByte(4)
      ..write(obj.conflictType)
      ..writeByte(5)
      ..write(obj.fairId)
      ..writeByte(6)
      ..write(obj.sourceDeviceId)
      ..writeByte(7)
      ..write(obj.localValueJson)
      ..writeByte(8)
      ..write(obj.incomingValueJson)
      ..writeByte(9)
      ..write(obj.status)
      ..writeByte(10)
      ..write(obj.detectedAtEpoch)
      ..writeByte(11)
      ..write(obj.resolvedAtEpoch)
      ..writeByte(12)
      ..write(obj.resolvedBy)
      ..writeByte(13)
      ..write(obj.resolutionNotes);
  }
}
