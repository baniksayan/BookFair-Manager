import 'dart:math';

import '../../../book_fairs/domain/entities/investment.dart';
import '../../../book_fairs/domain/entities/partner.dart';
import '../../../expenses/domain/entities/expense.dart';
import '../../../inventory/domain/entities/purchase_batch.dart';
import '../../../payments/domain/entities/payment_record.dart';
import '../../../sales/domain/entities/sale_receipt.dart';
import '../entities/partner_loan.dart';
import '../entities/partner_settlement.dart';
import '../entities/profit_sharing_agreement.dart';
import '../entities/provisional_cost_resolution.dart';

/// Pure mathematical calculation engine for fair closing, profit sharing, and partner settlement.
class SettlementCalculator {
  const SettlementCalculator();

  /// Computes deterministic integer paise profit distribution with no paise lost or created.
  ///
  /// Guarantees that:
  ///   `sum(allocatedShares.values) == distributableProfitPaise` exactly.
  Map<String, int> distributeProfitDeterministic({
    required int distributableProfitPaise,
    required Map<String, double> partnerShares,
  }) {
    if (distributableProfitPaise <= 0 || partnerShares.isEmpty) {
      return {for (final pid in partnerShares.keys) pid: 0};
    }

    final allocated = <String, int>{};
    int cumulativeAllocated = 0;

    // 1. Initial floor allocation
    for (final entry in partnerShares.entries) {
      final sharePaise = (distributableProfitPaise * (entry.value / 100.0))
          .floor();
      allocated[entry.key] = sharePaise;
      cumulativeAllocated += sharePaise;
    }

    // 2. Deterministic remainder allocation (distribute remainder 1 paise at a time
    // to partners with highest percentage, tie-breaking deterministically by partnerId)
    int remainder = distributableProfitPaise - cumulativeAllocated;
    if (remainder > 0) {
      final sortedPartnerIds = partnerShares.keys.toList()
        ..sort((a, b) {
          final comp = partnerShares[b]!.compareTo(partnerShares[a]!);
          return comp != 0 ? comp : a.compareTo(b);
        });

      int index = 0;
      while (remainder > 0 && sortedPartnerIds.isNotEmpty) {
        final pid = sortedPartnerIds[index % sortedPartnerIds.length];
        allocated[pid] = (allocated[pid] ?? 0) + 1;
        remainder--;
        index++;
      }
    }

    return allocated;
  }

  /// Computes deterministic integer paise loss absorption among partners with no paise lost or created.
  ///
  /// Guarantees that:
  ///   `sum(absorbedLoss.values) == netLossPaise` exactly.
  Map<String, int> distributeLossDeterministic({
    required int netLossPaise,
    required Map<String, double> partnerShares,
  }) {
    if (netLossPaise <= 0 || partnerShares.isEmpty) {
      return {for (final pid in partnerShares.keys) pid: 0};
    }

    final allocated = <String, int>{};
    int cumulativeAllocated = 0;

    // 1. Initial floor allocation
    for (final entry in partnerShares.entries) {
      final sharePaise = (netLossPaise * (entry.value / 100.0)).floor();
      allocated[entry.key] = sharePaise;
      cumulativeAllocated += sharePaise;
    }

    // 2. Deterministic remainder allocation (distribute remainder 1 paise at a time
    // to partners with highest share percentage, tie-breaking deterministically by partnerId)
    int remainder = netLossPaise - cumulativeAllocated;
    if (remainder > 0) {
      final sortedPartnerIds = partnerShares.keys.toList()
        ..sort((a, b) {
          final comp = partnerShares[b]!.compareTo(partnerShares[a]!);
          return comp != 0 ? comp : a.compareTo(b);
        });

      int index = 0;
      while (remainder > 0 && sortedPartnerIds.isNotEmpty) {
        final pid = sortedPartnerIds[index % sortedPartnerIds.length];
        allocated[pid] = (allocated[pid] ?? 0) + 1;
        remainder--;
        index++;
      }
    }

    return allocated;
  }

  /// Calculates expected closing cash for daily drawer audit.
  int calculateExpectedClosingCash({
    required int openingFloatPaise,
    required int cashSalesPaise,
    required int cashRefundsPaise,
    required int cashExpensesPaise,
    required int cashPartnerContributionsPaise,
    required int cashWithdrawalsPaise,
    int cashPartnerLoanAdvancesPaise = 0,
    int cashLoanRepaymentsPaise = 0,
    int cashReimbursementsPaise = 0,
    int otherCashInflowsPaise = 0,
    int otherCashOutflowsPaise = 0,
  }) {
    return openingFloatPaise +
        cashSalesPaise -
        cashRefundsPaise -
        cashExpensesPaise +
        cashPartnerContributionsPaise +
        cashPartnerLoanAdvancesPaise +
        otherCashInflowsPaise -
        cashLoanRepaymentsPaise -
        cashReimbursementsPaise -
        cashWithdrawalsPaise -
        otherCashOutflowsPaise;
  }

  /// Computes comprehensive fair settlement positions for all partners participating in a fair.
  List<PartnerSettlement> calculateFairSettlement({
    required String fairId,
    required List<Partner> partners,
    required List<Expense> expenses,
    required List<PaymentRecord> payments,
    required List<Investment> investments,
    required List<PartnerLoan> loans,
    required List<SaleReceipt> receipts,
    required List<PurchaseBatch> purchaseBatches,
    required List<ProvisionalCostResolution> costResolutions,
    required ProfitSharingAgreement agreement,
    int capitalReturnPercentage = 0, // 0 to 100% of capital returned if agreed
    String settlementNotes = '',
  }) {
    // 1. Sales and COGS analytics
    final validReceipts = receipts.where((r) => r.fairId == fairId).toList();
    final totalGrossSalesPaise = validReceipts.fold<int>(
      0,
      (sum, r) => sum + r.totalAmountPaise,
    );
    final totalSalesRefundsPaise = validReceipts.fold<int>(
      0,
      (sum, r) => sum + r.refundedAmountPaise,
    );
    final netSalesRevenuePaise = totalGrossSalesPaise - totalSalesRefundsPaise;

    int verifiedCogsPaise = 0;
    int provisionalCogsPaise = 0;
    int provisionalRevenuePaise = 0;

    // Index cost resolutions by saleItemId
    final resolvedMap = <String, int>{};
    for (final res in costResolutions) {
      if (res.fairId == fairId) {
        resolvedMap[res.saleItemId] =
            (resolvedMap[res.saleItemId] ?? 0) + res.reconciledQuantity;
      }
    }

    for (final r in validReceipts) {
      for (final item in r.items) {
        final restockedQty = r.getRestockedReturnQuantityForItem(item.id);
        final netCogsQty = max<int>(0, item.quantity - restockedQty);
        final netSoldQty = max<int>(0, item.quantity - item.returnedQuantity);

        final effectiveLineNet = item.quantity > 0
            ? ((item.lineTotalPaise * netSoldQty) / item.quantity).round()
            : 0;

        if (item.isCostProvisional) {
          final resolvedQty = resolvedMap[item.id] ?? 0;
          if (resolvedQty >= netSoldQty) {
            // Fully resolved via purchase batch
            // Use the adjustment from resolutions
            final itemResolutions = costResolutions.where(
              (cr) => cr.saleItemId == item.id,
            );
            int resolvedCost = 0;
            for (final ir in itemResolutions) {
              resolvedCost += ir.reconciledQuantity * ir.finalUnitCostPaise;
            }
            verifiedCogsPaise += resolvedCost;
          } else {
            // Partially or totally unresolved
            provisionalCogsPaise += (netCogsQty * item.unitCostPaise);
            provisionalRevenuePaise += effectiveLineNet;
          }
        } else {
          verifiedCogsPaise += (netCogsQty * item.unitCostPaise);
        }
      }
    }

    // 2. Operating Expenses
    final validExpenses = expenses
        .where((e) => e.fairId == fairId && !e.isCancelled)
        .toList();
    final totalExpensesPaise = validExpenses.fold<int>(
      0,
      (sum, e) => sum + e.amountPaise,
    );

    // 3. Operating Net Profit
    final totalCogsPaise = verifiedCogsPaise + provisionalCogsPaise;
    final operatingNetProfitPaise =
        netSalesRevenuePaise - totalCogsPaise - totalExpensesPaise;

    // 4. Reserve / Holdback for unresolved provisional costs
    // Reserve the provisional gross profit or estimated provisional revenue to avoid over-distribution
    final totalHoldbackPaise = max<int>(
      0,
      provisionalRevenuePaise - provisionalCogsPaise,
    );
    final distributableProfitPaise = max<int>(
      0,
      operatingNetProfitPaise - totalHoldbackPaise,
    );

    // 5. Deterministic Profit / Loss Distribution
    final Map<String, int> profitSharesPaise;
    if (operatingNetProfitPaise < 0) {
      final netLossPaise = -operatingNetProfitPaise;
      final lossShares = distributeLossDeterministic(
        netLossPaise: netLossPaise,
        partnerShares: agreement.partnerShares,
      );
      profitSharesPaise = {
        for (final entry in lossShares.entries) entry.key: -entry.value,
      };
    } else {
      profitSharesPaise = distributeProfitDeterministic(
        distributableProfitPaise: distributableProfitPaise,
        partnerShares: agreement.partnerShares,
      );
    }

    // 6. Build Partner Settlement statements
    final settlements = <PartnerSettlement>[];
    final now = DateTime.now();

    for (final partner in partners) {
      final pid = partner.id;

      // Capital & Non-cash investments
      final partnerInvestments = investments.where(
        (i) => i.fairId == fairId && i.partnerId == pid,
      );
      int capitalInvestedPaise = 0;
      int nonCashContributionsPaise = 0;

      for (final inv in partnerInvestments) {
        if (inv.contributionType == ContributionType.cash ||
            inv.contributionType == ContributionType.online) {
          capitalInvestedPaise += inv.amountPaise;
        } else {
          nonCashContributionsPaise += inv.amountPaise;
        }
      }

      // Partner Loans
      final partnerLoans = loans.where(
        (l) => l.fairId == fairId && l.partnerId == pid,
      );
      final loansDisbursedPaise = partnerLoans.fold<int>(
        0,
        (sum, l) => sum + l.disbursedAmountPaise,
      );
      final loansRepaidPaise = partnerLoans.fold<int>(
        0,
        (sum, l) => sum + l.repaidAmountPaise,
      );
      final outstandingLoanPaise = max<int>(
        0,
        loansDisbursedPaise - loansRepaidPaise,
      );

      // Personal Expenses & Reimbursements
      final personalExpenses = validExpenses.where(
        (e) => e.paidByPartnerId == pid && e.paidFromAccountId == null,
      );
      final personallyPaidExpensesPaise = personalExpenses.fold<int>(
        0,
        (sum, e) => sum + e.amountPaise,
      );

      final reimbursementPayments = payments.where(
        (p) =>
            p.fairId == fairId &&
            p.relatedEntityType == 'reimbursement' &&
            p.recipientPartnerId == pid,
      );
      final reimbursementsReceivedPaise = reimbursementPayments.fold<int>(
        0,
        (sum, p) => sum + p.amountPaise,
      );
      final outstandingReimbursementPaise = max<int>(
        0,
        personallyPaidExpensesPaise - reimbursementsReceivedPaise,
      );

      // Profit Share
      final partnerProfitPct = agreement.partnerShares[pid] ?? 0.0;
      final partnerProfitSharePaise = profitSharesPaise[pid] ?? 0;

      // Capital Returned
      final capitalReturnedPaise = capitalReturnPercentage > 0
          ? ((capitalInvestedPaise * capitalReturnPercentage) / 100).round()
          : 0;

      // Profit already distributed
      final distributionPayments = payments.where(
        (p) =>
            p.fairId == fairId &&
            p.relatedEntityType == 'partner_profit_distribution' &&
            p.recipientPartnerId == pid,
      );
      final totalDistributedPaise = distributionPayments.fold<int>(
        0,
        (sum, p) => sum + p.amountPaise,
      );

      // Previous drawings/withdrawals taken by this partner during the fair
      final drawingPayments = payments.where(
        (p) =>
            p.fairId == fairId &&
            p.relatedEntityType == 'partner_withdrawal' &&
            p.recipientPartnerId == pid,
      );
      final previousDrawingsPaise = drawingPayments.fold<int>(
        0,
        (sum, p) => sum + p.amountPaise,
      );

      // Remaining profit entitlement (or negative loss burden)
      final remainingProfitPaise = partnerProfitSharePaise > 0
          ? max<int>(0, partnerProfitSharePaise - totalDistributedPaise)
          : partnerProfitSharePaise;

      // Net Payable = Outstanding Reimbursement + Outstanding Loan + Remaining Profit/Loss + Capital Returned - Previous Drawings
      final netPayablePaise =
          outstandingReimbursementPaise +
          outstandingLoanPaise +
          remainingProfitPaise +
          capitalReturnedPaise -
          previousDrawingsPaise;

      settlements.add(
        PartnerSettlement(
          id: '${fairId}_settlement_$pid',
          fairId: fairId,
          partnerId: pid,
          partnerName: partner.fullName,
          settlementDate: now,
          capitalInvestedPaise: capitalInvestedPaise,
          nonCashContributionsPaise: nonCashContributionsPaise,
          partnerLoansDisbursedPaise: loansDisbursedPaise,
          partnerLoansRepaidPaise: loansRepaidPaise,
          outstandingLoanPaise: outstandingLoanPaise,
          personallyPaidExpensesPaise: personallyPaidExpensesPaise,
          reimbursementsReceivedPaise: reimbursementsReceivedPaise,
          outstandingReimbursementPaise: outstandingReimbursementPaise,
          profitSharePercentage: partnerProfitPct,
          profitSharePaise: partnerProfitSharePaise,
          capitalReturnedPaise: capitalReturnedPaise,
          totalDistributedPaise: totalDistributedPaise,
          previousDrawingsPaise: previousDrawingsPaise,
          netPayablePaise: netPayablePaise,
          payoutStatus: netPayablePaise == 0 && partnerProfitSharePaise > 0
              ? SettlementPayoutStatus.settled
              : SettlementPayoutStatus.approved,
          notes: settlementNotes,
          createdAt: now,
          updatedAt: now,
        ),
      );
    }

    return settlements;
  }
}
