import 'package:hive/hive.dart';

import '../../../../core/database/database_constants.dart';
import '../../domain/entities/device_identity.dart';

/// Hive database model for [DeviceIdentity].
class DeviceIdentityModel extends HiveObject {
  DeviceIdentityModel({
    required this.deviceId,
    required this.deviceName,
    required this.appVersion,
    required this.schemaVersion,
    required this.firstRegisteredAtEpoch,
    required this.lastActiveAtEpoch,
  });

  factory DeviceIdentityModel.fromEntity(DeviceIdentity entity) {
    return DeviceIdentityModel(
      deviceId: entity.deviceId,
      deviceName: entity.deviceName,
      appVersion: entity.appVersion,
      schemaVersion: entity.schemaVersion,
      firstRegisteredAtEpoch: entity.firstRegisteredAt.millisecondsSinceEpoch,
      lastActiveAtEpoch: entity.lastActiveAt.millisecondsSinceEpoch,
    );
  }

  final String deviceId;
  final String deviceName;
  final String appVersion;
  final int schemaVersion;
  final int firstRegisteredAtEpoch;
  final int lastActiveAtEpoch;

  DeviceIdentity toEntity() {
    return DeviceIdentity(
      deviceId: deviceId,
      deviceName: deviceName,
      appVersion: appVersion,
      schemaVersion: schemaVersion,
      firstRegisteredAt: DateTime.fromMillisecondsSinceEpoch(firstRegisteredAtEpoch),
      lastActiveAt: DateTime.fromMillisecondsSinceEpoch(lastActiveAtEpoch),
    );
  }
}

/// Binary serializer and deserializer for [DeviceIdentityModel].
class DeviceIdentityAdapter extends TypeAdapter<DeviceIdentityModel> {
  @override
  final int typeId = DatabaseConstants.deviceIdentityTypeId;

  @override
  DeviceIdentityModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return DeviceIdentityModel(
      deviceId: fields[0] as String,
      deviceName: fields[1] as String,
      appVersion: fields[2] as String,
      schemaVersion: fields[3] as int,
      firstRegisteredAtEpoch: fields[4] as int,
      lastActiveAtEpoch: fields[5] as int,
    );
  }

  @override
  void write(BinaryWriter writer, DeviceIdentityModel obj) {
    writer
      ..writeByte(6)
      ..writeByte(0)
      ..write(obj.deviceId)
      ..writeByte(1)
      ..write(obj.deviceName)
      ..writeByte(2)
      ..write(obj.appVersion)
      ..writeByte(3)
      ..write(obj.schemaVersion)
      ..writeByte(4)
      ..write(obj.firstRegisteredAtEpoch)
      ..writeByte(5)
      ..write(obj.lastActiveAtEpoch);
  }
}
