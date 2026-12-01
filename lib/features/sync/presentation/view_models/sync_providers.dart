import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/device_identity.dart';
import '../../domain/entities/exchange_package_log.dart';
import '../../domain/entities/sync_conflict.dart';
import '../../domain/repositories/exchange_history_repository.dart';
import '../../domain/repositories/sync_conflict_repository.dart';
import '../../domain/services/device_identity_service.dart';
import '../../domain/services/entity_json_serializer.dart';
import '../../domain/services/sync_change_tracker.dart';
import '../../services/export/data_exchange_export_service.dart';
import '../../services/import/import_validator_service.dart';
import '../../services/merge/entity_merge_engine.dart';

final entityJsonSerializerProvider = Provider<EntityJsonSerializer>((ref) {
  return const EntityJsonSerializer();
});

final deviceIdentityServiceProvider = Provider<DeviceIdentityService>((ref) {
  return DeviceIdentityServiceImpl();
});

final syncChangeTrackerProvider = Provider<SyncChangeTracker>((ref) {
  return SyncChangeTrackerImpl(
    deviceIdentityService: ref.watch(deviceIdentityServiceProvider),
  );
});

final dataExchangeExportServiceProvider = Provider<DataExchangeExportService>((ref) {
  return DataExchangeExportServiceImpl(
    deviceIdentityService: ref.watch(deviceIdentityServiceProvider),
    changeTracker: ref.watch(syncChangeTrackerProvider),
    serializer: ref.watch(entityJsonSerializerProvider),
  );
});

final importValidatorServiceProvider = Provider<ImportValidatorService>((ref) {
  return ImportValidatorServiceImpl(
    serializer: ref.watch(entityJsonSerializerProvider),
  );
});

final entityMergeEngineProvider = Provider<EntityMergeEngine>((ref) {
  return EntityMergeEngineImpl(
    serializer: ref.watch(entityJsonSerializerProvider),
    deviceIdentityService: ref.watch(deviceIdentityServiceProvider),
  );
});

final syncConflictRepositoryProvider = Provider<SyncConflictRepository>((ref) {
  return SyncConflictRepositoryImpl(
    serializer: ref.watch(entityJsonSerializerProvider),
  );
});

final exchangeHistoryRepositoryProvider = Provider<ExchangeHistoryRepository>((ref) {
  return ExchangeHistoryRepositoryImpl();
});

// --- State Notifiers ---

class DeviceIdentityNotifier extends AsyncNotifier<DeviceIdentity> {
  @override
  Future<DeviceIdentity> build() async {
    final service = ref.watch(deviceIdentityServiceProvider);
    return service.getOrCreateDeviceIdentity();
  }

  Future<void> updateName(String newName) async {
    final service = ref.read(deviceIdentityServiceProvider);
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => service.updateDeviceName(newName));
  }
}

final deviceIdentityNotifierProvider =
    AsyncNotifierProvider<DeviceIdentityNotifier, DeviceIdentity>(DeviceIdentityNotifier.new);

class SyncConflictsNotifier extends AsyncNotifier<List<SyncConflict>> {
  @override
  Future<List<SyncConflict>> build() async {
    final repo = ref.watch(syncConflictRepositoryProvider);
    return repo.getConflicts(status: SyncConflictStatus.quarantined);
  }

  Future<void> resolve({
    required String conflictId,
    required SyncConflictStatus resolution,
    required String resolvingUserId,
    required String notes,
  }) async {
    final repo = ref.read(syncConflictRepositoryProvider);
    await repo.resolveConflict(
      conflictId: conflictId,
      resolution: resolution,
      resolvingUserId: resolvingUserId,
      notes: notes,
    );
    ref.invalidateSelf();
  }
}

final syncConflictsNotifierProvider =
    AsyncNotifierProvider<SyncConflictsNotifier, List<SyncConflict>>(SyncConflictsNotifier.new);

class ExchangeHistoryNotifier extends AsyncNotifier<List<ExchangePackageLog>> {
  @override
  Future<List<ExchangePackageLog>> build() async {
    final repo = ref.watch(exchangeHistoryRepositoryProvider);
    return repo.getLogs();
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
  }
}

final exchangeHistoryNotifierProvider =
    AsyncNotifierProvider<ExchangeHistoryNotifier, List<ExchangePackageLog>>(ExchangeHistoryNotifier.new);
