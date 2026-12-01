import 'package:hive/hive.dart';

import '../../../../core/database/database_constants.dart';
import '../../domain/entities/exchange_package_log.dart';

/// Hive database model for [ExchangePackageLog].
class ExchangePackageLogModel extends HiveObject {
  ExchangePackageLogModel({
    required this.packageId,
    required this.direction,
    required this.exportType,
    this.fairId,
    required this.sourceDeviceId,
    this.targetDeviceId,
    required this.createdAtEpoch,
    required this.sha256Checksum,
    required this.recordsCount,
    required this.conflictsCount,
    required this.status,
    required this.summaryJson,
  });

  factory ExchangePackageLogModel.fromEntity(ExchangePackageLog entity) {
    return ExchangePackageLogModel(
      packageId: entity.packageId,
      direction: entity.direction.name,
      exportType: entity.exportType.name,
      fairId: entity.fairId,
      sourceDeviceId: entity.sourceDeviceId,
      targetDeviceId: entity.targetDeviceId,
      createdAtEpoch: entity.createdAt.millisecondsSinceEpoch,
      sha256Checksum: entity.sha256Checksum,
      recordsCount: entity.recordsCount,
      conflictsCount: entity.conflictsCount,
      status: entity.status.name,
      summaryJson: entity.summaryJson,
    );
  }

  final String packageId;
  final String direction;
  final String exportType;
  final String? fairId;
  final String sourceDeviceId;
  final String? targetDeviceId;
  final int createdAtEpoch;
  final String sha256Checksum;
  final int recordsCount;
  final int conflictsCount;
  final String status;
  final String summaryJson;

  ExchangePackageLog toEntity() {
    return ExchangePackageLog(
      packageId: packageId,
      direction: ExchangeDirection.fromString(direction),
      exportType: ExchangeExportType.fromString(exportType),
      fairId: fairId,
      sourceDeviceId: sourceDeviceId,
      targetDeviceId: targetDeviceId,
      createdAt: DateTime.fromMillisecondsSinceEpoch(createdAtEpoch),
      sha256Checksum: sha256Checksum,
      recordsCount: recordsCount,
      conflictsCount: conflictsCount,
      status: ExchangeLogStatus.fromString(status),
      summaryJson: summaryJson,
    );
  }
}

/// Binary serializer and deserializer for [ExchangePackageLogModel].
class ExchangePackageLogAdapter extends TypeAdapter<ExchangePackageLogModel> {
  @override
  final int typeId = DatabaseConstants.exchangePackageLogTypeId;

  @override
  ExchangePackageLogModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return ExchangePackageLogModel(
      packageId: fields[0] as String,
      direction: fields[1] as String,
      exportType: fields[2] as String,
      fairId: fields[3] as String?,
      sourceDeviceId: fields[4] as String,
      targetDeviceId: fields[5] as String?,
      createdAtEpoch: fields[6] as int,
      sha256Checksum: fields[7] as String,
      recordsCount: fields[8] as int,
      conflictsCount: fields[9] as int,
      status: fields[10] as String,
      summaryJson: fields[11] as String,
    );
  }

  @override
  void write(BinaryWriter writer, ExchangePackageLogModel obj) {
    writer
      ..writeByte(12)
      ..writeByte(0)
      ..write(obj.packageId)
      ..writeByte(1)
      ..write(obj.direction)
      ..writeByte(2)
      ..write(obj.exportType)
      ..writeByte(3)
      ..write(obj.fairId)
      ..writeByte(4)
      ..write(obj.sourceDeviceId)
      ..writeByte(5)
      ..write(obj.targetDeviceId)
      ..writeByte(6)
      ..write(obj.createdAtEpoch)
      ..writeByte(7)
      ..write(obj.sha256Checksum)
      ..writeByte(8)
      ..write(obj.recordsCount)
      ..writeByte(9)
      ..write(obj.conflictsCount)
      ..writeByte(10)
      ..write(obj.status)
      ..writeByte(11)
      ..write(obj.summaryJson);
  }
}
