import 'package:uuid/uuid.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_constants.dart';
import '../../data/models/device_identity_model.dart';
import '../entities/device_identity.dart';

abstract class DeviceIdentityService {
  Future<DeviceIdentity> getOrCreateDeviceIdentity({String? defaultName});
  Future<DeviceIdentity> updateDeviceName(String newName);
  Future<void> touchLastActive();
}

class DeviceIdentityServiceImpl implements DeviceIdentityService {
  DeviceIdentityServiceImpl({AppDatabase? db, Uuid? uuid})
      : _db = db ?? const AppDatabase(),
        _uuid = uuid ?? const Uuid();

  final AppDatabase _db;
  final Uuid _uuid;

  static const String _defaultDeviceIdKey = 'primary_device_id';

  @override
  Future<DeviceIdentity> getOrCreateDeviceIdentity({String? defaultName}) async {
    final box = _db.deviceIdentities;
    if (box.isNotEmpty) {
      final first = box.values.first;
      return first.toEntity();
    }

    // Check if ID was saved in metadata
    final metaBox = _db.metadata;
    var deviceId = metaBox.get(_defaultDeviceIdKey) as String?;
    if (deviceId == null || deviceId.isEmpty) {
      deviceId = 'dev_${_uuid.v4()}';
      await metaBox.put(_defaultDeviceIdKey, deviceId);
      await metaBox.flush();
    }

    final now = DateTime.now();
    final identity = DeviceIdentity(
      deviceId: deviceId,
      deviceName: defaultName ?? 'BookFair Station',
      appVersion: '1.0.0',
      schemaVersion: DatabaseConstants.currentSchemaVersion,
      firstRegisteredAt: now,
      lastActiveAt: now,
    );

    await box.put(deviceId, DeviceIdentityModel.fromEntity(identity));
    await box.flush();
    return identity;
  }

  @override
  Future<DeviceIdentity> updateDeviceName(String newName) async {
    final current = await getOrCreateDeviceIdentity();
    final updated = current.copyWith(
      deviceName: newName,
      lastActiveAt: DateTime.now(),
    );
    await _db.deviceIdentities.put(
      updated.deviceId,
      DeviceIdentityModel.fromEntity(updated),
    );
    await _db.deviceIdentities.flush();
    return updated;
  }

  @override
  Future<void> touchLastActive() async {
    final box = _db.deviceIdentities;
    if (box.isNotEmpty) {
      final current = box.values.first.toEntity();
      final updated = current.copyWith(lastActiveAt: DateTime.now());
      await box.put(
        updated.deviceId,
        DeviceIdentityModel.fromEntity(updated),
      );
    }
  }
}
