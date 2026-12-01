import '../../../sales/domain/entities/sale_item.dart';
import '../entities/daily_cash_reconciliation.dart';
import '../entities/fair_closing_snapshot.dart';
import '../entities/inventory_transfer.dart';
import '../entities/partner_loan.dart';
import '../entities/partner_settlement.dart';
import '../entities/profit_sharing_agreement.dart';
import '../entities/provisional_cost_resolution.dart';

abstract interface class SettlementRepository {
  // --- 1. Daily Cash & Digital Collection Audit ---
  Future<DailyCashReconciliation> recordDailyReconciliation(
    DailyCashReconciliation reconciliation,
  );
  Future<List<DailyCashReconciliation>> getReconciliationsForFair(
    String fairId,
  );
  Future<DailyCashReconciliation?> getReconciliationById(String id);

  // --- 2. Profit Sharing Agreements ---
  Future<ProfitSharingAgreement?> getAgreementForFair(String fairId);
  Future<ProfitSharingAgreement> saveAgreement(
    ProfitSharingAgreement agreement,
  );
  Future<ProfitSharingAgreement> approveAgreement({
    required String fairId,
    required String partnerId,
  });

  // --- 3. Partner Loans ---
  Future<PartnerLoan> recordPartnerLoanDisbursement({
    required String fairId,
    required String partnerId,
    required int loanAmountPaise,
    required String paymentMethod,
    String? destinationAccountId,
    String terms = '',
    String notes = '',
    required String clientRequestId,
  });

  Future<PartnerLoan> recordPartnerLoanRepayment({
    required String fairId,
    required String loanId,
    required int repaymentAmountPaise,
    required String paymentMethod,
    required String sourceAccountId,
    String notes = '',
    required String clientRequestId,
  });

  Future<List<PartnerLoan>> getLoansForFair(String fairId);

  // --- 4. Partner Contributions ---
  Future<void> recordCashContribution({
    required String fairId,
    required String partnerId,
    required int amountPaise,
    required String paymentMethod,
    required String destinationAccountId,
    String? referenceNumber,
    String notes = '',
    required String clientRequestId,
  });

  Future<void> recordNonCashContribution({
    required String fairId,
    required String partnerId,
    required String assetCategory,
    required String description,
    required int valuationPaise,
    String? bookId,
    int quantity = 1,
    String notes = '',
    required String clientRequestId,
  });

  // --- 5. Partner Reimbursements ---
  Future<void> reimbursePartner({
    required String fairId,
    required String partnerId,
    required int amountPaise,
    required String sourceAccountId,
    required String paymentMethod,
    String notes = '',
    required String clientRequestId,
  });

  // --- 6. Provisional Cost Reconciliation ---
  Future<List<SaleItem>> getProvisionalSaleItems({required String fairId});

  Future<ProvisionalCostResolution> resolveProvisionalCost({
    required String fairId,
    required String saleReceiptId,
    required String saleItemId,
    required String purchaseBatchId,
    required String purchaseItemId,
    required int reconciledQuantity,
    required String reconciledByUserId,
    String notes = '',
    required String clientRequestId,
  });

  Future<List<ProvisionalCostResolution>> getResolutionsForFair(String fairId);

  // --- 7. Guided Fair Closing & Reopening ---
  Future<List<PartnerSettlement>> previewSettlement(String fairId);

  Future<FairClosingSnapshot> closeFair({
    required String fairId,
    required String closedByUserId,
    String notes = '',
    List<String> approvalPartnerIds = const [],
    required String clientRequestId,
  });

  Future<void> reopenFair({
    required String fairId,
    required String reopenedByUserId,
    required String reason,
    required String clientRequestId,
  });

  Future<FairClosingSnapshot?> getFairClosingSnapshot(String fairId);
  Future<List<FairClosingSnapshot>> getSnapshotHistoryForFair(String fairId);

  // --- 8. Inventory Carry-Forward (Stock Transfer) ---
  Future<InventoryTransfer> transferInventory({
    required String sourceFairId,
    required String destinationFairId,
    required String responsiblePartnerId,
    required List<TransferItem> items,
    String notes = '',
    required String clientRequestId,
  });

  Future<InventoryTransfer> cancelTransfer({
    required String fairId,
    required String transferId,
    required String cancelledByUserId,
    String notes = '',
    required String clientRequestId,
  });

  Future<List<InventoryTransfer>> getTransfersForFair(String fairId);

  // --- 9. Settlement Profit Distribution Payout ---
  Future<void> payoutProfitDistribution({
    required String fairId,
    required String partnerId,
    required int amountPaise,
    required String sourceAccountId,
    required String paymentMethod,
    String notes = '',
    required String clientRequestId,
  });
}
