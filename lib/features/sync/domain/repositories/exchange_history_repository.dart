import '../../../../core/database/app_database.dart';
import '../entities/exchange_package_log.dart';

abstract class ExchangeHistoryRepository {
  Future<List<ExchangePackageLog>> getLogs({String? fairId, ExchangeDirection? direction});
  Future<ExchangePackageLog?> getLog(String packageId);
  Future<void> deleteLog(String packageId);
}

class ExchangeHistoryRepositoryImpl implements ExchangeHistoryRepository {
  ExchangeHistoryRepositoryImpl({AppDatabase? db}) : _db = db ?? const AppDatabase();

  final AppDatabase _db;

  @override
  Future<List<ExchangePackageLog>> getLogs({
    String? fairId,
    ExchangeDirection? direction,
  }) async {
    var list = _db.exchangePackageLogs.values.map((m) => m.toEntity()).toList();

    if (fairId != null) {
      list = list.where((l) => l.fairId == fairId || l.fairId == null).toList();
    }
    if (direction != null) {
      list = list.where((l) => l.direction == direction).toList();
    }

    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  Future<ExchangePackageLog?> getLog(String packageId) async {
    final model = _db.exchangePackageLogs.get(packageId);
    return model?.toEntity();
  }

  @override
  Future<void> deleteLog(String packageId) async {
    await _db.exchangePackageLogs.delete(packageId);
    await _db.exchangePackageLogs.flush();
  }
}
