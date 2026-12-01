import '../../../../core/database/app_database.dart';
import '../models/daily_cash_reconciliation_model.dart';
import '../models/fair_closing_snapshot_model.dart';
import '../models/inventory_transfer_model.dart';
import '../models/partner_loan_model.dart';
import '../models/partner_settlement_model.dart';
import '../models/profit_sharing_agreement_model.dart';
import '../models/provisional_cost_resolution_model.dart';

abstract interface class SettlementLocalDataSource {
  // Daily Cash Reconciliations
  List<DailyCashReconciliationModel> getReconciliationsForFair(String fairId);
  DailyCashReconciliationModel? getReconciliationById(String id);
  Future<void> saveReconciliation(DailyCashReconciliationModel model);

  // Profit Sharing Agreements
  ProfitSharingAgreementModel? getAgreementForFair(String fairId);
  List<ProfitSharingAgreementModel> getAgreementHistoryForFair(String fairId);
  Future<void> saveAgreement(ProfitSharingAgreementModel model);

  // Partner Settlements
  List<PartnerSettlementModel> getSettlementsForFair(String fairId);
  PartnerSettlementModel? getSettlementById(String id);
  Future<void> saveSettlement(PartnerSettlementModel model);
  Future<void> saveSettlements(List<PartnerSettlementModel> models);

  // Provisional Cost Resolutions
  List<ProvisionalCostResolutionModel> getResolutionsForFair(String fairId);
  List<ProvisionalCostResolutionModel> getResolutionsForSaleItem(
    String saleItemId,
  );
  Future<void> saveResolution(ProvisionalCostResolutionModel model);

  // Inventory Transfers
  List<InventoryTransferModel> getTransfersForFair(String fairId);
  InventoryTransferModel? getTransferById(String id);
  Future<void> saveTransfer(InventoryTransferModel model);

  // Fair Closing Snapshots
  FairClosingSnapshotModel? getSnapshotForFair(String fairId);
  List<FairClosingSnapshotModel> getSnapshotHistoryForFair(String fairId);
  List<FairClosingSnapshotModel> getAllSnapshots();
  Future<void> saveSnapshot(FairClosingSnapshotModel model);

  // Partner Loans
  List<PartnerLoanModel> getLoansForFair(String fairId);
  PartnerLoanModel? getLoanById(String id);
  Future<void> saveLoan(PartnerLoanModel model);
}

class SettlementLocalDataSourceImpl implements SettlementLocalDataSource {
  const SettlementLocalDataSourceImpl(this._db);

  final AppDatabase _db;

  @override
  List<DailyCashReconciliationModel> getReconciliationsForFair(String fairId) {
    return _db.dailyCashReconciliations.values
        .where((r) => r.fairId == fairId)
        .toList()
      ..sort(
        (a, b) =>
            b.reconciliationDateEpoch.compareTo(a.reconciliationDateEpoch),
      );
  }

  @override
  DailyCashReconciliationModel? getReconciliationById(String id) {
    return _db.dailyCashReconciliations.get(id);
  }

  @override
  Future<void> saveReconciliation(DailyCashReconciliationModel model) async {
    await _db.dailyCashReconciliations.put(model.id, model);
    await _db.dailyCashReconciliations.flush();
  }

  @override
  ProfitSharingAgreementModel? getAgreementForFair(String fairId) {
    final list =
        _db.profitSharingAgreements.values
            .where((a) => a.fairId == fairId)
            .toList()
          ..sort((a, b) => b.version.compareTo(a.version));
    return list.isNotEmpty ? list.first : null;
  }

  @override
  List<ProfitSharingAgreementModel> getAgreementHistoryForFair(String fairId) {
    return _db.profitSharingAgreements.values
        .where((a) => a.fairId == fairId)
        .toList()
      ..sort((a, b) => b.version.compareTo(a.version));
  }

  @override
  Future<void> saveAgreement(ProfitSharingAgreementModel model) async {
    await _db.profitSharingAgreements.put(model.id, model);
    await _db.profitSharingAgreements.flush();
  }

  @override
  List<PartnerSettlementModel> getSettlementsForFair(String fairId) {
    return _db.partnerSettlements.values
        .where((s) => s.fairId == fairId)
        .toList();
  }

  @override
  PartnerSettlementModel? getSettlementById(String id) {
    return _db.partnerSettlements.get(id);
  }

  @override
  Future<void> saveSettlement(PartnerSettlementModel model) async {
    await _db.partnerSettlements.put(model.id, model);
    await _db.partnerSettlements.flush();
  }

  @override
  Future<void> saveSettlements(List<PartnerSettlementModel> models) async {
    final map = {for (final m in models) m.id: m};
    await _db.partnerSettlements.putAll(map);
    await _db.partnerSettlements.flush();
  }

  @override
  List<ProvisionalCostResolutionModel> getResolutionsForFair(String fairId) {
    return _db.provisionalCostResolutions.values
        .where((r) => r.fairId == fairId)
        .toList();
  }

  @override
  List<ProvisionalCostResolutionModel> getResolutionsForSaleItem(
    String saleItemId,
  ) {
    return _db.provisionalCostResolutions.values
        .where((r) => r.saleItemId == saleItemId)
        .toList();
  }

  @override
  Future<void> saveResolution(ProvisionalCostResolutionModel model) async {
    await _db.provisionalCostResolutions.put(model.id, model);
    await _db.provisionalCostResolutions.flush();
  }

  @override
  List<InventoryTransferModel> getTransfersForFair(String fairId) {
    return _db.inventoryTransfers.values
        .where((t) => t.sourceFairId == fairId || t.destinationFairId == fairId)
        .toList()
      ..sort((a, b) => b.transferDateEpoch.compareTo(a.transferDateEpoch));
  }

  @override
  InventoryTransferModel? getTransferById(String id) {
    return _db.inventoryTransfers.get(id);
  }

  @override
  Future<void> saveTransfer(InventoryTransferModel model) async {
    await _db.inventoryTransfers.put(model.id, model);
    await _db.inventoryTransfers.flush();
  }

  @override
  FairClosingSnapshotModel? getSnapshotForFair(String fairId) {
    final list =
        _db.fairClosingSnapshots.values
            .where((s) => s.fairId == fairId)
            .toList()
          ..sort((a, b) {
            final cmp = b.closedAtEpoch.compareTo(a.closedAtEpoch);
            return cmp != 0
                ? cmp
                : b.updatedAtEpoch.compareTo(a.updatedAtEpoch);
          });
    return list.isNotEmpty ? list.first : null;
  }

  @override
  List<FairClosingSnapshotModel> getSnapshotHistoryForFair(String fairId) {
    return _db.fairClosingSnapshots.values
        .where((s) => s.fairId == fairId)
        .toList()
      ..sort((a, b) {
        final cmp = b.closedAtEpoch.compareTo(a.closedAtEpoch);
        return cmp != 0 ? cmp : b.updatedAtEpoch.compareTo(a.updatedAtEpoch);
      });
  }

  @override
  List<FairClosingSnapshotModel> getAllSnapshots() {
    return _db.fairClosingSnapshots.values.toList();
  }

  @override
  Future<void> saveSnapshot(FairClosingSnapshotModel model) async {
    await _db.fairClosingSnapshots.put(model.id, model);
    await _db.fairClosingSnapshots.flush();
  }

  @override
  List<PartnerLoanModel> getLoansForFair(String fairId) {
    return _db.partnerLoans.values.where((l) => l.fairId == fairId).toList()
      ..sort((a, b) => b.loanDateEpoch.compareTo(a.loanDateEpoch));
  }

  @override
  PartnerLoanModel? getLoanById(String id) {
    return _db.partnerLoans.get(id);
  }

  @override
  Future<void> saveLoan(PartnerLoanModel model) async {
    await _db.partnerLoans.put(model.id, model);
    await _db.partnerLoans.flush();
  }
}
