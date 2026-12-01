import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/app_database.dart';
import '../../../accounting/presentation/view_models/accounting_providers.dart';
import '../../../sales/domain/entities/sale_item.dart';
import '../../data/datasources/settlement_local_datasource.dart';
import '../../data/repositories/settlement_repository_impl.dart';
import '../../domain/entities/daily_cash_reconciliation.dart';
import '../../domain/entities/fair_closing_snapshot.dart';
import '../../domain/entities/inventory_transfer.dart';
import '../../domain/entities/partner_loan.dart';
import '../../domain/entities/partner_settlement.dart';
import '../../domain/entities/profit_sharing_agreement.dart';
import '../../domain/entities/provisional_cost_resolution.dart';
import '../../domain/repositories/settlement_repository.dart';
import '../../domain/services/settlement_calculator.dart';

final settlementLocalDataSourceProvider = Provider<SettlementLocalDataSource>((
  ref,
) {
  final db = ref.watch(appDatabaseProvider);
  return SettlementLocalDataSourceImpl(db);
});

final settlementCalculatorProvider = Provider<SettlementCalculator>((ref) {
  return const SettlementCalculator();
});

final settlementRepositoryProvider = Provider<SettlementRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final dataSource = ref.watch(settlementLocalDataSourceProvider);
  final calculator = ref.watch(settlementCalculatorProvider);
  final accountingCalc = ref.watch(accountingCalculatorProvider);
  return SettlementRepositoryImpl(
    db: db,
    dataSource: dataSource,
    calculator: calculator,
    accountingCalculator: accountingCalc,
  );
});

/// Stream of daily cash reconciliations for a fair.
final dailyReconciliationsStreamProvider =
    StreamProvider.family<List<DailyCashReconciliation>, String>((ref, fairId) {
      final db = ref.watch(appDatabaseProvider);
      final repo = ref.watch(settlementRepositoryProvider);
      final controller = StreamController<List<DailyCashReconciliation>>();

      Future<void> emit() async {
        if (!controller.isClosed) {
          final list = await repo.getReconciliationsForFair(fairId);
          controller.add(list);
        }
      }

      emit();
      final sub = db.dailyCashReconciliations.watch().listen((_) => emit());
      controller.onCancel = () => sub.cancel();
      return controller.stream;
    });

/// Stream of partner loans for a fair.
final partnerLoansStreamProvider =
    StreamProvider.family<List<PartnerLoan>, String>((ref, fairId) {
      final db = ref.watch(appDatabaseProvider);
      final repo = ref.watch(settlementRepositoryProvider);
      final controller = StreamController<List<PartnerLoan>>();

      Future<void> emit() async {
        if (!controller.isClosed) {
          final list = await repo.getLoansForFair(fairId);
          controller.add(list);
        }
      }

      emit();
      final sub = db.partnerLoans.watch().listen((_) => emit());
      controller.onCancel = () => sub.cancel();
      return controller.stream;
    });

/// Stream of inventory transfers for a fair.
final inventoryTransfersStreamProvider =
    StreamProvider.family<List<InventoryTransfer>, String>((ref, fairId) {
      final db = ref.watch(appDatabaseProvider);
      final repo = ref.watch(settlementRepositoryProvider);
      final controller = StreamController<List<InventoryTransfer>>();

      Future<void> emit() async {
        if (!controller.isClosed) {
          final list = await repo.getTransfersForFair(fairId);
          controller.add(list);
        }
      }

      emit();
      final sub = db.inventoryTransfers.watch().listen((_) => emit());
      controller.onCancel = () => sub.cancel();
      return controller.stream;
    });

/// Stream of unresolved provisional sale items for a fair.
final provisionalSaleItemsStreamProvider =
    StreamProvider.family<List<SaleItem>, String>((ref, fairId) {
      final db = ref.watch(appDatabaseProvider);
      final repo = ref.watch(settlementRepositoryProvider);
      final controller = StreamController<List<SaleItem>>();

      Future<void> emit() async {
        if (!controller.isClosed) {
          final list = await repo.getProvisionalSaleItems(fairId: fairId);
          controller.add(list);
        }
      }

      emit();
      final sub1 = db.saleItems.watch().listen((_) => emit());
      final sub2 = db.provisionalCostResolutions.watch().listen((_) => emit());
      controller.onCancel = () {
        sub1.cancel();
        sub2.cancel();
      };
      return controller.stream;
    });

/// Stream of provisional cost resolutions for a fair.
final provisionalResolutionsStreamProvider =
    StreamProvider.family<List<ProvisionalCostResolution>, String>((
      ref,
      fairId,
    ) {
      final db = ref.watch(appDatabaseProvider);
      final repo = ref.watch(settlementRepositoryProvider);
      final controller = StreamController<List<ProvisionalCostResolution>>();

      Future<void> emit() async {
        if (!controller.isClosed) {
          final list = await repo.getResolutionsForFair(fairId);
          controller.add(list);
        }
      }

      emit();
      final sub = db.provisionalCostResolutions.watch().listen((_) => emit());
      controller.onCancel = () => sub.cancel();
      return controller.stream;
    });

/// Future provider calculating current preview settlement positions for a fair.
final fairSettlementPreviewProvider =
    FutureProvider.family<List<PartnerSettlement>, String>((ref, fairId) async {
      final repo = ref.watch(settlementRepositoryProvider);
      return repo.previewSettlement(fairId);
    });

/// Provider fetching the active profit sharing agreement for a fair.
final profitSharingAgreementProvider =
    FutureProvider.family<ProfitSharingAgreement?, String>((ref, fairId) async {
      final repo = ref.watch(settlementRepositoryProvider);
      return repo.getAgreementForFair(fairId);
    });

/// Provider fetching the immutable fair closing snapshot if closed.
final fairClosingSnapshotProvider =
    FutureProvider.family<FairClosingSnapshot?, String>((ref, fairId) async {
      final repo = ref.watch(settlementRepositoryProvider);
      return repo.getFairClosingSnapshot(fairId);
    });
