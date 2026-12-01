import 'dart:convert';

import '../../../../core/database/app_database.dart';
import '../../../book_fairs/data/models/partner_model.dart';
import '../../../inventory/data/models/book_model.dart';
import '../../../inventory/data/models/supplier_model.dart';
import '../../data/models/sync_conflict_model.dart';
import '../entities/sync_conflict.dart';
import '../services/entity_json_serializer.dart';

abstract class SyncConflictRepository {
  Future<List<SyncConflict>> getConflicts({
    SyncConflictStatus? status,
    String? fairId,
  });

  Future<SyncConflict?> getConflict(String conflictId);

  Future<SyncConflict> resolveConflict({
    required String conflictId,
    required SyncConflictStatus resolution,
    required String resolvingUserId,
    required String notes,
  });
}

class SyncConflictRepositoryImpl implements SyncConflictRepository {
  SyncConflictRepositoryImpl({
    AppDatabase? db,
    EntityJsonSerializer? serializer,
  })  : _db = db ?? const AppDatabase(),
        _serializer = serializer ?? const EntityJsonSerializer();

  final AppDatabase _db;
  final EntityJsonSerializer _serializer;

  @override
  Future<List<SyncConflict>> getConflicts({
    SyncConflictStatus? status,
    String? fairId,
  }) async {
    var list = _db.syncConflicts.values.map((m) => m.toEntity()).toList();

    if (status != null) {
      list = list.where((c) => c.status == status).toList();
    }
    if (fairId != null) {
      list = list.where((c) => c.fairId == fairId || c.fairId == null).toList();
    }

    list.sort((a, b) => b.detectedAt.compareTo(a.detectedAt));
    return list;
  }

  @override
  Future<SyncConflict?> getConflict(String conflictId) async {
    final model = _db.syncConflicts.get(conflictId);
    return model?.toEntity();
  }

  @override
  Future<SyncConflict> resolveConflict({
    required String conflictId,
    required SyncConflictStatus resolution,
    required String resolvingUserId,
    required String notes,
  }) async {
    final model = _db.syncConflicts.get(conflictId);
    if (model == null) {
      throw ArgumentError('Conflict with ID "$conflictId" does not exist.');
    }

    final entity = model.toEntity();
    final updated = entity.copyWith(
      status: resolution,
      resolvedAt: DateTime.now().toUtc(),
      resolvedBy: resolvingUserId,
      resolutionNotes: notes,
    );

    // If accepting incoming for mutable records (books, partners, suppliers)
    if (resolution == SyncConflictStatus.resolvedAcceptIncoming ||
        resolution == SyncConflictStatus.authorizedOverride) {
      try {
        final incomingMap = jsonDecode(entity.incomingValueJson) as Map<String, dynamic>;
        final id = entity.entityId;

        if (entity.entityType == 'books') {
          final book = _serializer.deserializeBook(incomingMap);
          await _db.books.put(id, BookModel.fromEntity(book));
        } else if (entity.entityType == 'partners') {
          final partner = _serializer.deserializePartner(incomingMap);
          await _db.partners.put(id, PartnerModel.fromEntity(partner));
        } else if (entity.entityType == 'suppliers') {
          final supplier = _serializer.deserializeSupplier(incomingMap);
          await _db.suppliers.put(id, SupplierModel.fromEntity(supplier));
        }
      } catch (_) {
        // Safe fallback
      }
    }

    await _db.syncConflicts.put(
      conflictId,
      SyncConflictModel.fromEntity(updated),
    );
    await _db.syncConflicts.flush();
    return updated;
  }
}
