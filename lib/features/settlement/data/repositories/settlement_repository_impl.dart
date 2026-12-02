import 'dart:convert';
import 'dart:math';

import 'package:uuid/uuid.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_exceptions.dart';
import '../../../accounting/domain/services/accounting_calculator.dart';
import '../../../book_fairs/data/models/activity_log_model.dart';
import '../../../book_fairs/data/models/book_fair_model.dart';
import '../../../book_fairs/data/models/investment_model.dart';
import '../../../book_fairs/domain/entities/activity_log.dart';
import '../../../cashbook/data/datasources/financial_operation_local_datasource.dart';
import '../../../cashbook/data/models/account_transaction_model.dart';
import '../../../cashbook/domain/services/financial_operation_coordinator.dart';
import '../../../inventory/data/models/book_model.dart';
import '../../../inventory/data/models/stock_movement_model.dart';
import '../../../inventory/domain/entities/stock_movement.dart';
import '../../../payments/data/models/payment_record_model.dart';
import '../../../sales/domain/entities/sale_item.dart';
import '../../domain/entities/daily_cash_reconciliation.dart';
import '../../domain/entities/fair_closing_snapshot.dart';
import '../../domain/entities/inventory_transfer.dart';
import '../../domain/entities/partner_loan.dart';
import '../../domain/entities/partner_settlement.dart';
import '../../domain/entities/profit_sharing_agreement.dart';
import '../../domain/entities/provisional_cost_resolution.dart';
import '../../domain/repositories/settlement_repository.dart';
import '../../domain/services/settlement_calculator.dart';
import '../datasources/settlement_local_datasource.dart';
import '../models/daily_cash_reconciliation_model.dart';
import '../models/fair_closing_snapshot_model.dart';
import '../models/inventory_transfer_model.dart';
import '../models/partner_loan_model.dart';
import '../models/profit_sharing_agreement_model.dart';
import '../models/provisional_cost_resolution_model.dart';

class SettlementRepositoryImpl implements SettlementRepository {
  SettlementRepositoryImpl({
    required this.db,
    required this.dataSource,
    FinancialOperationCoordinator? coordinator,
    SettlementCalculator? calculator,
    AccountingCalculator? accountingCalculator,
    Uuid? uuid,
  }) : _coordinator =
           coordinator ??
           FinancialOperationCoordinator(
             journalDataSource: FinancialOperationLocalDataSourceImpl(db),
             uuid: uuid,
           ),
       _calculator = calculator ?? const SettlementCalculator(),
       _accountingCalculator =
           accountingCalculator ?? const AccountingCalculator(),
       _uuid = uuid ?? const Uuid();

  final AppDatabase db;
  final SettlementLocalDataSource dataSource;
  final FinancialOperationCoordinator _coordinator;
  final SettlementCalculator _calculator;
  final AccountingCalculator _accountingCalculator;
  final Uuid _uuid;

  void _validateFairNotClosed(String fairId, String operationName) {
    if (fairId.isEmpty) return;
    final fair = db.bookFairs.get(fairId);
    if (fair == null) {
      throw ValidationException('Fair "$fairId" not found');
    }
    if (fair.closingDateEpoch != null) {
      throw ValidationException(
        'Cannot perform $operationName on closed fair "${fair.name}". Reopening authorization is required.',
      );
    }
  }

  // --- 1. Daily Cash & Digital Collection Audit ---

  @override
  Future<DailyCashReconciliation> recordDailyReconciliation(
    DailyCashReconciliation reconciliation,
  ) async {
    if (reconciliation.fairId.trim().isEmpty) {
      throw const ValidationException('Fair ID cannot be empty');
    }
    _validateFairNotClosed(reconciliation.fairId, 'daily cash reconciliation');
    final fair = db.bookFairs.get(reconciliation.fairId);
    if (fair == null) {
      throw ValidationException('Fair "${reconciliation.fairId}" not found');
    }

    final model = DailyCashReconciliationModel.fromEntity(reconciliation);
    await dataSource.saveReconciliation(model);

    // Record activity log
    final log = ActivityLogModel(
      id: _uuid.v4(),
      fairId: reconciliation.fairId,
      title: 'Daily Cash Reconciliation',
      subtitle:
          'Expected ₹${(reconciliation.expectedClosingCashPaise / 100).toStringAsFixed(2)}, Discrepancy ₹${(reconciliation.discrepancyPaise / 100).toStringAsFixed(2)}',
      amount:
          '₹${(reconciliation.actualPhysicalCashPaise / 100).toStringAsFixed(2)}',
      type: ActivityLogType.fairUpdated.name,
      timestampEpoch: DateTime.now().millisecondsSinceEpoch,
    );
    await db.activityLogs.put(log.id, log);

    return reconciliation;
  }

  @override
  Future<List<DailyCashReconciliation>> getReconciliationsForFair(
    String fairId,
  ) async {
    return dataSource
        .getReconciliationsForFair(fairId)
        .map((m) => m.toEntity())
        .toList();
  }

  @override
  Future<DailyCashReconciliation?> getReconciliationById(String id) async {
    return dataSource.getReconciliationById(id)?.toEntity();
  }

  // --- 2. Profit Sharing Agreements ---

  @override
  Future<ProfitSharingAgreement?> getAgreementForFair(String fairId) async {
    final existing = dataSource.getAgreementForFair(fairId);
    if (existing != null) {
      return existing.toEntity();
    }

    // If no agreement exists yet, honor configured partner percentages (if summing to ~100%)
    // before falling back to an equal-split agreement.
    final partners = db.partners.values
        .where((p) => p.fairId == fairId)
        .toList();
    if (partners.isEmpty) return null;

    final shares = <String, double>{};
    double configuredSum = 0.0;
    for (final p in partners) {
      final pct = p.profitSharingPercentage ?? 0.0;
      shares[p.id] = pct;
      configuredSum += pct;
    }

    final now = DateTime.now();
    final defaultAgreement =
        (configuredSum > 0 && (configuredSum - 100.0).abs() <= 0.1)
        ? ProfitSharingAgreement(
            id: _uuid.v4(),
            fairId: fairId,
            method: ProfitSharingMethod.customPercentage,
            partnerShares: shares,
            effectiveDate: now,
            notes: 'Configured from partner equity percentages',
            createdAt: now,
            updatedAt: now,
          )
        : ProfitSharingAgreement.createEqual(
            id: _uuid.v4(),
            fairId: fairId,
            partnerIds: partners.map((p) => p.id).toList(),
            effectiveDate: now,
            notes: 'Initial default equal split agreement',
          );
    await dataSource.saveAgreement(
      ProfitSharingAgreementModel.fromEntity(defaultAgreement),
    );
    return defaultAgreement;
  }

  @override
  Future<ProfitSharingAgreement> saveAgreement(
    ProfitSharingAgreement agreement,
  ) async {
    _validateFairNotClosed(
      agreement.fairId,
      'profit sharing agreement modification',
    );
    agreement.validateInvariants();

    final existing = dataSource.getAgreementForFair(agreement.fairId);
    ProfitSharingAgreement toSave = agreement;

    if (existing != null && existing.isFinalized) {
      // Formal amendment requires incrementing version
      toSave = agreement.copyWith(
        version: existing.version + 1,
        updatedAt: DateTime.now(),
      );
    }

    final model = ProfitSharingAgreementModel.fromEntity(toSave);
    await dataSource.saveAgreement(model);

    final log = ActivityLogModel(
      id: _uuid.v4(),
      fairId: agreement.fairId,
      title: 'Profit Sharing Agreement Saved',
      subtitle:
          'Version ${toSave.version}, Method: ${toSave.method.displayName}',
      amount: '${toSave.partnerShares.length} Partners',
      type: ActivityLogType.fairUpdated.name,
      timestampEpoch: DateTime.now().millisecondsSinceEpoch,
    );
    await db.activityLogs.put(log.id, log);

    return toSave;
  }

  @override
  Future<ProfitSharingAgreement> approveAgreement({
    required String fairId,
    required String partnerId,
  }) async {
    _validateFairNotClosed(fairId, 'profit sharing agreement approval');
    final existing = await getAgreementForFair(fairId);
    if (existing == null) {
      throw const ValidationException(
        'No profit sharing agreement found for fair.',
      );
    }

    final currentApprovals = List<String>.from(existing.approvedByPartnerIds);
    if (!currentApprovals.contains(partnerId)) {
      currentApprovals.add(partnerId);
    }

    final fairPartners = db.partners.values
        .where((p) => p.fairId == fairId)
        .toList();
    final isFullyApproved =
        fairPartners.isNotEmpty &&
        fairPartners.every((p) => currentApprovals.contains(p.id));

    final updated = existing.copyWith(
      approvedByPartnerIds: currentApprovals,
      isFinalized: isFullyApproved,
      updatedAt: DateTime.now(),
    );

    await dataSource.saveAgreement(
      ProfitSharingAgreementModel.fromEntity(updated),
    );
    return updated;
  }

  // --- 3. Partner Loans ---

  @override
  Future<PartnerLoan> recordPartnerLoanDisbursement({
    required String fairId,
    required String partnerId,
    required int loanAmountPaise,
    required String paymentMethod,
    String? destinationAccountId,
    String terms = '',
    String notes = '',
    required String clientRequestId,
  }) async {
    _validateFairNotClosed(fairId, 'partner loan disbursement');
    if (loanAmountPaise <= 0) {
      throw const ValidationException('Loan amount must be greater than zero');
    }
    final partner = db.partners.get(partnerId);
    if (partner == null) {
      throw ValidationException('Partner "$partnerId" not found');
    }

    final loanId = clientRequestId.isNotEmpty
        ? 'loan_$clientRequestId'
        : _uuid.v4();
    final now = DateTime.now();

    final loan = PartnerLoan(
      id: loanId,
      fairId: fairId,
      partnerId: partnerId,
      partnerName: partner.fullName,
      loanAmountPaise: loanAmountPaise,
      disbursedAmountPaise: loanAmountPaise,
      repaidAmountPaise: 0,
      loanDate: now,
      paymentMethod: paymentMethod,
      destinationAccountId: destinationAccountId,
      terms: terms,
      notes: notes,
      createdAt: now,
      updatedAt: now,
    );

    if (destinationAccountId != null && destinationAccountId.isNotEmpty) {
      final account = db.cashbookAccounts.get(destinationAccountId);
      if (account == null) {
        throw ValidationException(
          'Destination account "$destinationAccountId" not found',
        );
      }

      await _coordinator.runCoordinatedOperation(
        fairId: fairId,
        operationType: 'partner_loan_disbursement',
        idempotencyKey: clientRequestId,
        amountPaise: loanAmountPaise,
        primaryEntityId: loanId,
        targetAccountId: destinationAccountId,
        payload: {
          'loanId': loanId,
          'partnerId': partnerId,
          'accountId': destinationAccountId,
        },
        affectedBoxes: [
          db.partnerLoans,
          db.accountTransactions,
          db.cashbookAccounts,
          db.paymentRecords,
        ],
        validateInvariants: () {
          if (loanAmountPaise <= 0) {
            throw const ValidationException('Invalid loan amount');
          }
        },
        executeWrites: (opId) async {
          final txId = _uuid.v4();
          final payId = _uuid.v4();

          final tx = AccountTransactionModel(
            id: txId,
            fairId: fairId,
            accountId: destinationAccountId,
            transactionType: 'partner_loan_inflow',
            direction: 'credit',
            amountPaise: loanAmountPaise,
            transactionDateEpoch: now.millisecondsSinceEpoch,
            referenceType: 'partner_loan',
            referenceId: loanId,
            description:
                'Partner loan from ${partner.fullName} disbursed to account',
            createdAtEpoch: now.millisecondsSinceEpoch,
          );
          await db.accountTransactions.put(tx.id, tx);

          final payment = PaymentRecordModel(
            id: payId,
            fairId: fairId,
            amountPaise: loanAmountPaise,
            paymentMethod: paymentMethod,
            paymentDateEpoch: now.millisecondsSinceEpoch,
            accountId: destinationAccountId,
            payerPartnerId: partnerId,
            relatedEntityType: 'partner_loan',
            relatedEntityId: loanId,
            notes: notes,
            createdAtEpoch: now.millisecondsSinceEpoch,
          );
          await db.paymentRecords.put(payment.id, payment);

          final updatedAccount = account.copyWith(
            currentBalancePaise: account.currentBalancePaise + loanAmountPaise,
            updatedAtEpoch: now.millisecondsSinceEpoch,
          );
          await db.cashbookAccounts.put(updatedAccount.id, updatedAccount);

          final model = PartnerLoanModel.fromEntity(loan);
          await dataSource.saveLoan(model);
          return loan;
        },
        rollbackWrites: (opId) async {
          await db.partnerLoans.delete(loanId);
        },
        onAlreadyCommitted: (existing) async {
          return dataSource.getLoanById(loanId)!.toEntity();
        },
      );
    } else {
      final model = PartnerLoanModel.fromEntity(loan);
      await dataSource.saveLoan(model);
    }

    return loan;
  }

  @override
  Future<PartnerLoan> recordPartnerLoanRepayment({
    required String fairId,
    required String loanId,
    required int repaymentAmountPaise,
    required String paymentMethod,
    required String sourceAccountId,
    String notes = '',
    required String clientRequestId,
  }) async {
    if (repaymentAmountPaise <= 0) {
      throw const ValidationException(
        'Repayment amount must be greater than zero',
      );
    }
    final loanModel = dataSource.getLoanById(loanId);
    if (loanModel == null) {
      throw ValidationException('Partner loan "$loanId" not found');
    }
    final loan = loanModel.toEntity();
    if (repaymentAmountPaise > loan.outstandingAmountPaise) {
      throw ValidationException(
        'Repayment amount (₹${(repaymentAmountPaise / 100).toStringAsFixed(2)}) exceeds outstanding loan debt (₹${(loan.outstandingAmountPaise / 100).toStringAsFixed(2)})',
      );
    }

    final account = db.cashbookAccounts.get(sourceAccountId);
    if (account == null) {
      throw ValidationException('Source account "$sourceAccountId" not found');
    }
    if (account.currentBalancePaise < repaymentAmountPaise) {
      throw ValidationException(
        'Insufficient funds in account "${account.accountName}". Balance: ₹${(account.currentBalancePaise / 100).toStringAsFixed(2)}, required: ₹${(repaymentAmountPaise / 100).toStringAsFixed(2)}',
      );
    }

    final now = DateTime.now();

    return _coordinator.runCoordinatedOperation<PartnerLoan>(
      fairId: fairId,
      operationType: 'partner_loan_repayment',
      idempotencyKey: clientRequestId,
      amountPaise: repaymentAmountPaise,
      primaryEntityId: loanId,
      sourceAccountId: sourceAccountId,
      payload: {
        'loanId': loanId,
        'partnerId': loan.partnerId,
        'accountId': sourceAccountId,
      },
      affectedBoxes: [
        db.partnerLoans,
        db.accountTransactions,
        db.cashbookAccounts,
        db.paymentRecords,
      ],
      validateInvariants: () {
        if (repaymentAmountPaise <= 0) {
          throw const ValidationException('Invalid repayment amount');
        }
      },
      executeWrites: (opId) async {
        final txId = _uuid.v4();
        final payId = _uuid.v4();

        final tx = AccountTransactionModel(
          id: txId,
          fairId: fairId,
          accountId: sourceAccountId,
          transactionType: 'partner_loan_repayment',
          direction: 'debit',
          amountPaise: repaymentAmountPaise,
          transactionDateEpoch: now.millisecondsSinceEpoch,
          referenceType: 'partner_loan_repayment',
          referenceId: loanId,
          description: 'Loan repayment to ${loan.partnerName}',
          createdAtEpoch: now.millisecondsSinceEpoch,
        );
        await db.accountTransactions.put(tx.id, tx);

        final payment = PaymentRecordModel(
          id: payId,
          fairId: fairId,
          amountPaise: repaymentAmountPaise,
          paymentMethod: paymentMethod,
          paymentDateEpoch: now.millisecondsSinceEpoch,
          accountId: sourceAccountId,
          recipientPartnerId: loan.partnerId,
          relatedEntityType: 'partner_loan_repayment',
          relatedEntityId: loanId,
          notes: notes,
          createdAtEpoch: now.millisecondsSinceEpoch,
        );
        await db.paymentRecords.put(payment.id, payment);

        final updatedAccount = account.copyWith(
          currentBalancePaise:
              account.currentBalancePaise - repaymentAmountPaise,
          updatedAtEpoch: now.millisecondsSinceEpoch,
        );
        await db.cashbookAccounts.put(updatedAccount.id, updatedAccount);

        final newRepaid = loan.repaidAmountPaise + repaymentAmountPaise;
        final newStatus = newRepaid >= loan.disbursedAmountPaise
            ? PartnerLoanStatus.repaid
            : PartnerLoanStatus.partiallyRepaid;

        final updatedLoan = loan.copyWith(
          repaidAmountPaise: newRepaid,
          status: newStatus,
          updatedAt: now,
        );
        await dataSource.saveLoan(PartnerLoanModel.fromEntity(updatedLoan));
        return updatedLoan;
      },
      rollbackWrites: (opId) async {},
      onAlreadyCommitted: (existing) async {
        return dataSource.getLoanById(loanId)!.toEntity();
      },
    );
  }

  @override
  Future<List<PartnerLoan>> getLoansForFair(String fairId) async {
    return dataSource.getLoansForFair(fairId).map((m) => m.toEntity()).toList();
  }

  // --- 4. Partner Contributions ---

  @override
  Future<void> recordCashContribution({
    required String fairId,
    required String partnerId,
    required int amountPaise,
    required String paymentMethod,
    required String destinationAccountId,
    String? referenceNumber,
    String notes = '',
    required String clientRequestId,
  }) async {
    _validateFairNotClosed(fairId, 'capital contribution');
    if (amountPaise <= 0) {
      throw const ValidationException(
        'Contribution amount must be greater than zero',
      );
    }
    final partner = db.partners.get(partnerId);
    if (partner == null) {
      throw ValidationException('Partner "$partnerId" not found');
    }
    final account = db.cashbookAccounts.get(destinationAccountId);
    if (account == null) {
      throw ValidationException(
        'Destination account "$destinationAccountId" not found',
      );
    }

    final investmentId = clientRequestId.isNotEmpty
        ? 'inv_$clientRequestId'
        : _uuid.v4();
    final now = DateTime.now();

    await _coordinator.runCoordinatedOperation<void>(
      fairId: fairId,
      operationType: 'partner_contribution',
      idempotencyKey: clientRequestId,
      amountPaise: amountPaise,
      primaryEntityId: investmentId,
      targetAccountId: destinationAccountId,
      payload: {
        'investmentId': investmentId,
        'partnerId': partnerId,
        'accountId': destinationAccountId,
      },
      affectedBoxes: [
        db.investments,
        db.accountTransactions,
        db.cashbookAccounts,
        db.paymentRecords,
      ],
      validateInvariants: () {
        if (amountPaise <= 0) {
          throw const ValidationException('Invalid contribution amount');
        }
      },
      executeWrites: (opId) async {
        final txId = _uuid.v4();
        final payId = _uuid.v4();

        final tx = AccountTransactionModel(
          id: txId,
          fairId: fairId,
          accountId: destinationAccountId,
          transactionType: 'partner_capital_inflow',
          direction: 'credit',
          amountPaise: amountPaise,
          transactionDateEpoch: now.millisecondsSinceEpoch,
          referenceType: 'investment',
          referenceId: investmentId,
          description:
              'Capital contribution from ${partner.fullName} deposited to ${account.accountName}',
          createdAtEpoch: now.millisecondsSinceEpoch,
        );
        await db.accountTransactions.put(tx.id, tx);

        final payment = PaymentRecordModel(
          id: payId,
          fairId: fairId,
          amountPaise: amountPaise,
          paymentMethod: paymentMethod,
          paymentDateEpoch: now.millisecondsSinceEpoch,
          accountId: destinationAccountId,
          payerPartnerId: partnerId,
          referenceNumber: referenceNumber,
          relatedEntityType: 'investment',
          relatedEntityId: investmentId,
          notes: notes,
          createdAtEpoch: now.millisecondsSinceEpoch,
        );
        await db.paymentRecords.put(payment.id, payment);

        final updatedAccount = account.copyWith(
          currentBalancePaise: account.currentBalancePaise + amountPaise,
          updatedAtEpoch: now.millisecondsSinceEpoch,
        );
        await db.cashbookAccounts.put(updatedAccount.id, updatedAccount);

        final inv = InvestmentModel(
          id: investmentId,
          fairId: fairId,
          partnerId: partnerId,
          amountPaise: amountPaise,
          contributionType: 'cash',
          paymentMethod: paymentMethod,
          contributionDateEpoch: now.millisecondsSinceEpoch,
          referenceNumber: referenceNumber,
          notes: notes,
          createdAtEpoch: now.millisecondsSinceEpoch,
          updatedAtEpoch: now.millisecondsSinceEpoch,
        );
        await db.investments.put(inv.id, inv);
      },
      rollbackWrites: (opId) async {
        await db.investments.delete(investmentId);
      },
      onAlreadyCommitted: (existing) async {},
    );
  }

  @override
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
  }) async {
    _validateFairNotClosed(fairId, 'non-cash contribution');
    if (valuationPaise <= 0) {
      throw const ValidationException(
        'Asset valuation must be greater than zero',
      );
    }
    final partner = db.partners.get(partnerId);
    if (partner == null) {
      throw ValidationException('Partner "$partnerId" not found');
    }

    final investmentId = clientRequestId.isNotEmpty
        ? 'inv_nc_$clientRequestId'
        : _uuid.v4();
    final now = DateTime.now();

    final contributionTypeStr =
        assetCategory.toLowerCase() == 'books' ||
            assetCategory.toLowerCase().contains('inventory')
        ? 'bookInventory'
        : (assetCategory.toLowerCase().contains('equipment')
              ? 'equipment'
              : 'other');

    final inv = InvestmentModel(
      id: investmentId,
      fairId: fairId,
      partnerId: partnerId,
      amountPaise: valuationPaise,
      contributionType: contributionTypeStr,
      paymentMethod: 'other',
      contributionDateEpoch: now.millisecondsSinceEpoch,
      referenceNumber: 'NON_CASH',
      notes: '$description | $notes',
      createdAtEpoch: now.millisecondsSinceEpoch,
      updatedAtEpoch: now.millisecondsSinceEpoch,
    );

    StockMovementModel? movement;
    if (bookId != null && bookId.isNotEmpty && quantity > 0) {
      final unitCost = (valuationPaise / quantity).round();
      movement = StockMovementModel(
        id: _uuid.v4(),
        fairId: fairId,
        bookId: bookId,
        quantity: quantity,
        movementType: StockMovementType.partnerContributionIn.name,
        referenceId: investmentId,
        movementDateEpoch: now.millisecondsSinceEpoch,
        notes:
            'In-kind partner book contribution by ${partner.fullName} ($valuationPaise paise, unit cost ${unitCost}p)',
        createdAtEpoch: now.millisecondsSinceEpoch,
      );
    }

    final log = ActivityLogModel(
      id: _uuid.v4(),
      fairId: fairId,
      title: 'Non-Cash Contribution',
      subtitle: '$assetCategory: $description by ${partner.fullName}',
      amount: '₹${(valuationPaise / 100).toStringAsFixed(2)}',
      type: ActivityLogType.investmentRecorded.name,
      timestampEpoch: now.millisecondsSinceEpoch,
    );

    await _coordinator.runCoordinatedOperation<void>(
      fairId: fairId,
      operationType: 'partner_non_cash_contribution',
      idempotencyKey: clientRequestId.isNotEmpty
          ? clientRequestId
          : investmentId,
      amountPaise: valuationPaise,
      primaryEntityId: investmentId,
      payload: {
        'investmentId': investmentId,
        'partnerId': partnerId,
        'fairId': fairId,
      },
      affectedBoxes: [db.investments, db.stockMovements],
      validateInvariants: () {
        if (valuationPaise <= 0) {
          throw const ValidationException('Invalid asset valuation');
        }
      },
      executeWrites: (opId) async {
        await db.investments.put(inv.id, inv);
        if (movement != null) {
          await db.stockMovements.put(movement.id, movement);
        }
        await db.activityLogs.put(log.id, log);
      },
      rollbackWrites: (opId) async {
        await db.investments.delete(investmentId);
        if (movement != null) {
          await db.stockMovements.delete(movement.id);
        }
      },
      onAlreadyCommitted: (existing) async {},
    );
  }

  // --- 5. Partner Reimbursements ---

  @override
  Future<void> reimbursePartner({
    required String fairId,
    required String partnerId,
    required int amountPaise,
    required String sourceAccountId,
    required String paymentMethod,
    String notes = '',
    required String clientRequestId,
  }) async {
    if (amountPaise <= 0) {
      throw const ValidationException(
        'Reimbursement amount must be greater than zero',
      );
    }
    final partner = db.partners.get(partnerId);
    if (partner == null) {
      throw ValidationException('Partner "$partnerId" not found');
    }
    final account = db.cashbookAccounts.get(sourceAccountId);
    if (account == null) {
      throw ValidationException('Source account "$sourceAccountId" not found');
    }
    if (account.currentBalancePaise < amountPaise) {
      throw ValidationException(
        'Insufficient balance in account "${account.accountName}". Balance: ₹${(account.currentBalancePaise / 100).toStringAsFixed(2)}, requested: ₹${(amountPaise / 100).toStringAsFixed(2)}',
      );
    }

    // Check outstanding reimbursement dues for this partner
    final allExpenses = db.expenses.values
        .where((e) => e.fairId == fairId && !e.isCancelled)
        .map((m) => m.toEntity())
        .toList();
    final allPayments = db.paymentRecords.values
        .where((p) => p.fairId == fairId)
        .map((m) => m.toEntity())
        .toList();
    final allInvestments = db.investments.values
        .where((i) => i.fairId == fairId)
        .map((m) => m.toEntity())
        .toList();

    _validateFairNotClosed(fairId, 'partner reimbursement');
    final duesSummaries = _accountingCalculator.calculatePartnerDues(
      partners: [partner.toEntity()],
      expenses: allExpenses,
      payments: allPayments,
      investments: allInvestments,
    );

    final due = duesSummaries.isNotEmpty
        ? duesSummaries.first.outstandingReimbursementPaise
        : 0;
    if (amountPaise > due) {
      throw ValidationException(
        'Reimbursement payment (₹${(amountPaise / 100).toStringAsFixed(2)}) exceeds outstanding due to ${partner.fullName} (₹${(due / 100).toStringAsFixed(2)})',
      );
    }

    final paymentId = clientRequestId.isNotEmpty
        ? 'reimb_pay_$clientRequestId'
        : _uuid.v4();
    final txId = clientRequestId.isNotEmpty
        ? 'reimb_tx_$clientRequestId'
        : _uuid.v4();
    final now = DateTime.now();

    await _coordinator.runCoordinatedOperation<void>(
      fairId: fairId,
      operationType: 'partner_reimbursement',
      idempotencyKey: clientRequestId,
      amountPaise: amountPaise,
      primaryEntityId: partnerId,
      secondaryEntityId: paymentId,
      sourceAccountId: sourceAccountId,
      payload: {
        'partnerId': partnerId,
        'paymentId': paymentId,
        'txId': txId,
        'accountId': sourceAccountId,
      },
      affectedBoxes: [
        db.accountTransactions,
        db.cashbookAccounts,
        db.paymentRecords,
      ],
      validateInvariants: () {
        if (amountPaise <= 0) {
          throw const ValidationException('Invalid reimbursement amount');
        }
      },
      executeWrites: (opId) async {
        final tx = AccountTransactionModel(
          id: txId,
          fairId: fairId,
          accountId: sourceAccountId,
          transactionType: 'partner_reimbursement',
          direction: 'debit',
          amountPaise: amountPaise,
          transactionDateEpoch: now.millisecondsSinceEpoch,
          referenceType: 'partner_reimbursement',
          referenceId: paymentId,
          description: 'Reimbursement payment to partner ${partner.fullName}',
          createdAtEpoch: now.millisecondsSinceEpoch,
        );
        await db.accountTransactions.put(tx.id, tx);

        final payment = PaymentRecordModel(
          id: paymentId,
          fairId: fairId,
          amountPaise: amountPaise,
          paymentMethod: paymentMethod,
          paymentDateEpoch: now.millisecondsSinceEpoch,
          accountId: sourceAccountId,
          recipientPartnerId: partnerId,
          relatedEntityType: 'reimbursement',
          relatedEntityId: partnerId,
          notes: notes,
          createdAtEpoch: now.millisecondsSinceEpoch,
        );
        await db.paymentRecords.put(payment.id, payment);

        final updatedAccount = account.copyWith(
          currentBalancePaise: account.currentBalancePaise - amountPaise,
          updatedAtEpoch: now.millisecondsSinceEpoch,
        );
        await db.cashbookAccounts.put(updatedAccount.id, updatedAccount);
      },
      rollbackWrites: (opId) async {},
      onAlreadyCommitted: (existing) async {},
    );
  }

  // --- 6. Provisional Cost Reconciliation ---

  @override
  Future<List<SaleItem>> getProvisionalSaleItems({
    required String fairId,
  }) async {
    final validReceiptIds = db.salesReceipts.values
        .where((r) => r.fairId == fairId)
        .map((r) => r.id)
        .toSet();

    final resolutions = dataSource.getResolutionsForFair(fairId);
    final resolvedQtyMap = <String, int>{};
    for (final res in resolutions) {
      resolvedQtyMap[res.saleItemId] =
          (resolvedQtyMap[res.saleItemId] ?? 0) + res.reconciledQuantity;
    }

    final provisionalItems = <SaleItem>[];
    for (final item in db.saleItems.values) {
      if (item.isCostProvisional && validReceiptIds.contains(item.receiptId)) {
        final entity = item.toEntity();
        final netSoldQty = max(0, entity.quantity - entity.returnedQuantity);
        final resolvedQty = resolvedQtyMap[item.id] ?? 0;
        if (resolvedQty < netSoldQty) {
          provisionalItems.add(entity);
        }
      }
    }
    return provisionalItems;
  }

  @override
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
  }) async {
    _validateFairNotClosed(fairId, 'provisional cost resolution');
    if (reconciledQuantity <= 0) {
      throw const ValidationException(
        'Reconciled quantity must be greater than zero',
      );
    }
    final saleItem = db.saleItems.get(saleItemId);
    if (saleItem == null) {
      throw ValidationException('Sale item "$saleItemId" not found');
    }
    if (!saleItem.isCostProvisional) {
      throw const ValidationException(
        'Cannot reconcile cost for an item that is not cost-provisional',
      );
    }

    final purchaseItem = db.purchaseItems.get(purchaseItemId);
    if (purchaseItem == null) {
      throw ValidationException('Purchase item "$purchaseItemId" not found');
    }

    // Check remaining provisional quantity
    final existingResolutions = dataSource.getResolutionsForSaleItem(
      saleItemId,
    );
    final previouslyResolvedQty = existingResolutions.fold<int>(
      0,
      (sum, r) => sum + r.reconciledQuantity,
    );
    final remainingQty = saleItem.quantity - previouslyResolvedQty;

    if (reconciledQuantity > remainingQty) {
      throw ValidationException(
        'Cannot reconcile $reconciledQuantity units: only $remainingQty provisional units remain unresolved for this item.',
      );
    }

    final resolutionId = clientRequestId.isNotEmpty
        ? 'res_$clientRequestId'
        : _uuid.v4();
    final now = DateTime.now();
    final finalUnitCost = purchaseItem.unitPurchaseCostPaise;

    final resolution = ProvisionalCostResolution(
      id: resolutionId,
      fairId: fairId,
      saleReceiptId: saleReceiptId,
      saleItemId: saleItemId,
      bookId: saleItem.bookId,
      reconciledQuantity: reconciledQuantity,
      originalEstimatedCostPaise: saleItem.unitCostPaise,
      finalUnitCostPaise: finalUnitCost,
      purchaseBatchId: purchaseBatchId,
      purchaseItemId: purchaseItemId,
      reconciledByUserId: reconciledByUserId,
      notes: notes,
      reconciledAt: now,
    );

    return await _coordinator
        .runCoordinatedOperation<ProvisionalCostResolution>(
          fairId: fairId,
          operationType: 'provisional_cost_resolution',
          idempotencyKey: clientRequestId.isNotEmpty
              ? clientRequestId
              : resolutionId,
          amountPaise: (resolution.costAdjustmentPaise).abs(),
          primaryEntityId: resolutionId,
          payload: {
            'resolutionId': resolutionId,
            'saleItemId': saleItemId,
            'fairId': fairId,
          },
          affectedBoxes: [db.provisionalCostResolutions],
          validateInvariants: () {},
          executeWrites: (opId) async {
            await dataSource.saveResolution(
              ProvisionalCostResolutionModel.fromEntity(resolution),
            );
            return resolution;
          },
          rollbackWrites: (opId) async {
            await db.provisionalCostResolutions.delete(resolutionId);
          },
          onAlreadyCommitted: (existing) async {
            final existingResolutions = dataSource.getResolutionsForSaleItem(
              saleItemId,
            );
            for (final r in existingResolutions) {
              if (r.id == resolutionId) return r.toEntity();
            }
            return resolution;
          },
        );
  }

  @override
  Future<List<ProvisionalCostResolution>> getResolutionsForFair(
    String fairId,
  ) async {
    return dataSource
        .getResolutionsForFair(fairId)
        .map((m) => m.toEntity())
        .toList();
  }

  // --- 7. Guided Fair Closing & Reopening ---

  @override
  Future<List<PartnerSettlement>> previewSettlement(String fairId) async {
    final partners = db.partners.values
        .where((p) => p.fairId == fairId)
        .map((m) => m.toEntity())
        .toList();
    final expenses = db.expenses.values
        .where((e) => e.fairId == fairId)
        .map((m) => m.toEntity())
        .toList();
    final payments = db.paymentRecords.values
        .where((p) => p.fairId == fairId)
        .map((m) => m.toEntity())
        .toList();
    final investments = db.investments.values
        .where((i) => i.fairId == fairId)
        .map((m) => m.toEntity())
        .toList();
    final loans = (await getLoansForFair(fairId));
    final receipts = db.salesReceipts.values
        .where((r) => r.fairId == fairId)
        .map((m) => m.toEntity())
        .toList();
    final purchaseBatches = db.purchaseBatches.values
        .where((b) => b.fairId == fairId)
        .map((m) => m.toEntity())
        .toList();
    final resolutions = (await getResolutionsForFair(fairId));

    final agreement =
        (await getAgreementForFair(fairId)) ??
        ProfitSharingAgreement.createEqual(
          id: _uuid.v4(),
          fairId: fairId,
          partnerIds: partners.map((p) => p.id).toList(),
          effectiveDate: DateTime.now(),
        );

    return _calculator.calculateFairSettlement(
      fairId: fairId,
      partners: partners,
      expenses: expenses,
      payments: payments,
      investments: investments,
      loans: loans,
      receipts: receipts,
      purchaseBatches: purchaseBatches,
      costResolutions: resolutions,
      agreement: agreement,
    );
  }

  @override
  Future<FairClosingSnapshot> closeFair({
    required String fairId,
    required String closedByUserId,
    String notes = '',
    List<String> approvalPartnerIds = const [],
    required String clientRequestId,
  }) async {
    if (closedByUserId.trim().isEmpty) {
      throw const ValidationException('Closing fair requires a valid user ID.');
    }
    final fairModel = db.bookFairs.get(fairId);
    if (fairModel == null) {
      throw ValidationException('Fair "$fairId" not found');
    }
    if (fairModel.closingDateEpoch != null) {
      throw ValidationException(
        'Fair "${fairModel.name}" is already closed. Reopening authorization is required to modify.',
      );
    }

    final settlements = await previewSettlement(fairId);
    final agreement = await getAgreementForFair(fairId);

    // Final inventory audit
    final movements = db.stockMovements.values
        .where((m) => m.fairId == fairId)
        .toList();
    final bookStockMap = <String, int>{};
    for (final m in movements) {
      final sign = m.toEntity().movementType.isAddition ? 1 : -1;
      bookStockMap[m.bookId] =
          (bookStockMap[m.bookId] ?? 0) + (m.quantity * sign);
    }

    final now = DateTime.now();
    final snapshotId = _uuid.v4();

    // Financial Metrics snapshot
    final expenses = db.expenses.values
        .where((e) => e.fairId == fairId)
        .map((m) => m.toEntity())
        .toList();
    final payments = db.paymentRecords.values
        .where((p) => p.fairId == fairId)
        .map((m) => m.toEntity())
        .toList();
    final accounts = db.cashbookAccounts.values
        .map((m) => m.toEntity())
        .toList();
    final batches = db.purchaseBatches.values
        .where((b) => b.fairId == fairId)
        .map((m) => m.toEntity())
        .toList();
    final investments = db.investments.values
        .where((i) => i.fairId == fairId)
        .map((m) => m.toEntity())
        .toList();
    final receipts = db.salesReceipts.values
        .where((r) => r.fairId == fairId)
        .map((m) => m.toEntity())
        .toList();

    final metrics = _accountingCalculator.calculateMetrics(
      expenses: expenses,
      accounts: accounts,
      payments: payments,
      purchaseBatches: batches,
      investments: investments,
      receipts: receipts,
    );

    final snapshot = FairClosingSnapshot(
      id: snapshotId,
      fairId: fairId,
      closedAt: now,
      closedByUserId: closedByUserId,
      fairDetailsJson: jsonEncode({
        'id': fairModel.id,
        'name': fairModel.name,
        'location': fairModel.location,
        'startDateEpoch': fairModel.startDateEpoch,
        'endDateEpoch': fairModel.endDateEpoch,
      }),
      financialMetricsJson: jsonEncode(metrics.toMap()),
      inventoryValuationJson: jsonEncode(bookStockMap),
      partnerContributionsJson: jsonEncode(
        investments.map((i) => i.amountPaise).toList(),
      ),
      partnerObligationsJson: jsonEncode(
        settlements.map((s) => s.netPayablePaise).toList(),
      ),
      profitSharingAgreementJson: jsonEncode({
        'method': agreement?.method.name ?? 'equal',
        'shares': agreement?.partnerShares ?? {},
      }),
      partnerSettlementsJson: jsonEncode(
        settlements
            .map(
              (s) => {
                'partnerId': s.partnerId,
                'partnerName': s.partnerName,
                'profitSharePaise': s.profitSharePaise,
                'netPayablePaise': s.netPayablePaise,
                'outstandingReimbursementPaise':
                    s.outstandingReimbursementPaise,
                'outstandingLoanPaise': s.outstandingLoanPaise,
              },
            )
            .toList(),
      ),
      approvalsJson: jsonEncode(approvalPartnerIds),
      unresolvedProvisionalItemsCount: (await getProvisionalSaleItems(
        fairId: fairId,
      )).length,
      notes: notes,
      createdAt: now,
      updatedAt: now,
    );

    await _coordinator.runCoordinatedOperation<void>(
      fairId: fairId,
      operationType: 'fair_closing',
      idempotencyKey: clientRequestId,
      amountPaise: 0,
      primaryEntityId: snapshotId,
      payload: {'snapshotId': snapshotId, 'fairId': fairId},
      affectedBoxes: [db.fairClosingSnapshots, db.bookFairs],
      validateInvariants: () {},
      executeWrites: (opId) async {
        await dataSource.saveSnapshot(
          FairClosingSnapshotModel.fromEntity(snapshot),
        );

        // Formally mark fair closing date
        final closedFair = BookFairModel(
          id: fairModel.id,
          name: fairModel.name,
          location: fairModel.location,
          city: fairModel.city,
          state: fairModel.state,
          startDateEpoch: fairModel.startDateEpoch,
          endDateEpoch: fairModel.endDateEpoch,
          setupDateEpoch: fairModel.setupDateEpoch,
          closingDateEpoch: now.millisecondsSinceEpoch,
          estimatedBudgetPaise: fairModel.estimatedBudgetPaise,
          initialInvestmentPaise: fairModel.initialInvestmentPaise,
          currency: fairModel.currency,
          partnerCount: fairModel.partnerCount,
          partnershipType: fairModel.partnershipType,
          initialPartnerSetup: fairModel.initialPartnerSetup,
          description: fairModel.description,
          operationalNotes: fairModel.operationalNotes,
          isDraft: fairModel.isDraft,
          isArchived: fairModel.isArchived,
          createdAtEpoch: fairModel.createdAtEpoch,
          updatedAtEpoch: now.millisecondsSinceEpoch,
        );
        await db.bookFairs.put(closedFair.id, closedFair);
      },
      rollbackWrites: (opId) async {
        await db.fairClosingSnapshots.delete(snapshotId);
      },
      onAlreadyCommitted: (existing) async {},
    );

    return snapshot;
  }

  @override
  Future<void> reopenFair({
    required String fairId,
    required String reopenedByUserId,
    required String reason,
    required String clientRequestId,
  }) async {
    if (reopenedByUserId.trim().isEmpty) {
      throw const ValidationException(
        'Reopening fair requires a valid user ID.',
      );
    }
    if (reason.trim().isEmpty) {
      throw const ValidationException(
        'Reopening fair requires a mandatory justification reason.',
      );
    }
    final fairModel = db.bookFairs.get(fairId);
    if (fairModel == null) {
      throw ValidationException('Fair "$fairId" not found');
    }
    if (fairModel.closingDateEpoch == null) {
      throw ValidationException('Fair "${fairModel.name}" is already open.');
    }

    final snapshotModel = dataSource.getSnapshotForFair(fairId);
    final now = DateTime.now();

    // Reopen fair
    final reopenedFair = BookFairModel(
      id: fairModel.id,
      name: fairModel.name,
      location: fairModel.location,
      city: fairModel.city,
      state: fairModel.state,
      startDateEpoch: fairModel.startDateEpoch,
      endDateEpoch: fairModel.endDateEpoch,
      setupDateEpoch: fairModel.setupDateEpoch,
      closingDateEpoch: null, // Clears closing timestamp
      estimatedBudgetPaise: fairModel.estimatedBudgetPaise,
      initialInvestmentPaise: fairModel.initialInvestmentPaise,
      currency: fairModel.currency,
      partnerCount: fairModel.partnerCount,
      partnershipType: fairModel.partnershipType,
      initialPartnerSetup: fairModel.initialPartnerSetup,
      description: fairModel.description,
      operationalNotes:
          '${fairModel.operationalNotes}\nReopened by $reopenedByUserId: $reason',
      isDraft: fairModel.isDraft,
      isArchived: fairModel.isArchived,
      createdAtEpoch: fairModel.createdAtEpoch,
      updatedAtEpoch: now.millisecondsSinceEpoch,
    );
    await db.bookFairs.put(reopenedFair.id, reopenedFair);

    if (snapshotModel != null) {
      final reopeningRevision = snapshotModel.toEntity().copyWith(
        id: '${snapshotModel.id}_reopened_${now.millisecondsSinceEpoch}',
        isReopened: true,
        reopenedAt: now,
        reopenedByUserId: reopenedByUserId,
        reopeningReason: reason,
        updatedAt: now,
      );
      await dataSource.saveSnapshot(
        FairClosingSnapshotModel.fromEntity(reopeningRevision),
      );
    }

    final log = ActivityLogModel(
      id: _uuid.v4(),
      fairId: fairId,
      title: 'Fair Reopened',
      subtitle: 'Reopened by $reopenedByUserId: $reason',
      amount: '',
      type: ActivityLogType.fairUpdated.name,
      timestampEpoch: now.millisecondsSinceEpoch,
    );
    await db.activityLogs.put(log.id, log);
  }

  @override
  Future<FairClosingSnapshot?> getFairClosingSnapshot(String fairId) async {
    return dataSource.getSnapshotForFair(fairId)?.toEntity();
  }

  @override
  Future<List<FairClosingSnapshot>> getSnapshotHistoryForFair(
    String fairId,
  ) async {
    return dataSource
        .getSnapshotHistoryForFair(fairId)
        .map((m) => m.toEntity())
        .toList();
  }

  // --- 8. Inventory Carry-Forward (Stock Transfer) ---

  @override
  Future<InventoryTransfer> transferInventory({
    required String sourceFairId,
    required String destinationFairId,
    required String responsiblePartnerId,
    required List<TransferItem> items,
    String notes = '',
    required String clientRequestId,
  }) async {
    if (sourceFairId == destinationFairId) {
      throw const ValidationException(
        'Source and destination fairs must be different for inventory carry-forward.',
      );
    }
    if (items.isEmpty) {
      throw const ValidationException(
        'Cannot execute inventory transfer with empty line items.',
      );
    }

    final sourceFair = db.bookFairs.get(sourceFairId);
    if (sourceFair == null) {
      throw ValidationException('Source fair "$sourceFairId" not found');
    }
    final destFair = db.bookFairs.get(destinationFairId);
    if (destFair == null) {
      throw ValidationException(
        'Destination fair "$destinationFairId" not found',
      );
    }

    // Pre-flight check: Verify sufficient physical stock in source fair for every requested book
    final sourceMovements = db.stockMovements.values
        .where((m) => m.fairId == sourceFairId)
        .toList();
    final sourceStockByBook = <String, int>{};
    for (final m in sourceMovements) {
      final sign = m.toEntity().movementType.isAddition ? 1 : -1;
      sourceStockByBook[m.bookId] =
          (sourceStockByBook[m.bookId] ?? 0) + (m.quantity * sign);
    }

    for (final item in items) {
      if (item.quantity <= 0) {
        throw ValidationException(
          'Transfer quantity for "${item.bookTitle}" must be greater than zero',
        );
      }
      final availableStock = sourceStockByBook[item.bookId] ?? 0;
      if (item.quantity > availableStock) {
        throw ValidationException(
          'Insufficient stock for "${item.bookTitle}" in source fair. Requested: ${item.quantity}, available: $availableStock',
        );
      }
    }

    final transferId = clientRequestId.isNotEmpty
        ? 'xfer_$clientRequestId'
        : _uuid.v4();
    final now = DateTime.now();
    final sourceMovementIds = <String>[];
    final destMovementIds = <String>[];
    final createdDestBookIds = <String>[];

    final transfer = InventoryTransfer(
      id: transferId,
      sourceFairId: sourceFairId,
      destinationFairId: destinationFairId,
      transferDate: now,
      responsiblePartnerId: responsiblePartnerId,
      items: items,
      status: TransferStatus.completed,
      notes: notes,
      sourceMovementIds: sourceMovementIds,
      destinationMovementIds: destMovementIds,
      createdAt: now,
      updatedAt: now,
    );

    return await _coordinator.runCoordinatedOperation<InventoryTransfer>(
      fairId: sourceFairId,
      operationType: 'inventory_transfer',
      idempotencyKey: clientRequestId.isNotEmpty ? clientRequestId : transferId,
      amountPaise: transfer.totalValuationPaise,
      primaryEntityId: transferId,
      payload: {
        'transferId': transferId,
        'sourceFairId': sourceFairId,
        'destinationFairId': destinationFairId,
        'itemsCount': items.length,
      },
      affectedBoxes: [db.stockMovements, db.inventoryTransfers, db.books],
      validateInvariants: () {},
      executeWrites: (opId) async {
        for (final item in items) {
          final outMoveId = _uuid.v4();
          final inMoveId = _uuid.v4();

          sourceMovementIds.add(outMoveId);
          destMovementIds.add(inMoveId);

          // 1. Source fair stock deduction
          final outMovement = StockMovementModel(
            id: outMoveId,
            fairId: sourceFairId,
            bookId: item.bookId,
            quantity: item.quantity,
            movementType: StockMovementType.transferOut.name,
            referenceId: transferId,
            movementDateEpoch: now.millisecondsSinceEpoch,
            notes:
                'Inventory carry-forward to ${destFair.name} (Transfer $transferId, unit cost ${item.unitCostBasisPaise}p)',
            createdAtEpoch: now.millisecondsSinceEpoch,
          );
          await db.stockMovements.put(outMovement.id, outMovement);

          // Find or create destination book record preserving unit cost basis
          final sourceBook = db.books.get(item.bookId);
          String destBookId = item.bookId;
          BookModel? existingDestBook;
          for (final b in db.books.values) {
            if (b.fairId == destinationFairId && b.isActive) {
              if (item.isbn.isNotEmpty &&
                  (b.isbn13 == item.isbn || b.isbn10 == item.isbn)) {
                existingDestBook = b;
                break;
              }
              if (b.title.trim().toLowerCase() ==
                  item.bookTitle.trim().toLowerCase()) {
                existingDestBook = b;
                break;
              }
            }
          }

          if (existingDestBook != null) {
            destBookId = existingDestBook.id;
          } else if (sourceBook != null) {
            destBookId = _uuid.v4();
            createdDestBookIds.add(destBookId);
            final newBook = BookModel(
              id: destBookId,
              fairId: destinationFairId,
              title: sourceBook.title,
              subtitle: sourceBook.subtitle,
              author: sourceBook.author,
              additionalAuthors: sourceBook.additionalAuthors,
              publisher: sourceBook.publisher,
              isbn10: sourceBook.isbn10,
              isbn13: sourceBook.isbn13,
              genre: sourceBook.genre,
              language: sourceBook.language,
              description: sourceBook.description,
              coverImagePath: sourceBook.coverImagePath,
              coverImageSource: sourceBook.coverImageSource,
              mrpPaise: sourceBook.mrpPaise,
              defaultSellingPricePaise: sourceBook.defaultSellingPricePaise,
              condition: sourceBook.condition,
              conditionNotes: sourceBook.conditionNotes,
              isPreviousStock: true,
              openingStockQuantity: 0,
              estimatedCostPaise: item.unitCostBasisPaise,
              isActive: true,
              createdAtEpoch: now.millisecondsSinceEpoch,
              updatedAtEpoch: now.millisecondsSinceEpoch,
            );
            await db.books.put(destBookId, newBook);
          }

          // 2. Destination fair stock addition (preserving original unit cost basis!)
          final inMovement = StockMovementModel(
            id: inMoveId,
            fairId: destinationFairId,
            bookId: destBookId,
            quantity: item.quantity,
            movementType: StockMovementType.transferIn.name,
            referenceId: transferId,
            movementDateEpoch: now.millisecondsSinceEpoch,
            notes:
                'Inventory carry-forward from ${sourceFair.name} (Transfer $transferId, unit cost ${item.unitCostBasisPaise}p)',
            createdAtEpoch: now.millisecondsSinceEpoch,
          );
          await db.stockMovements.put(inMovement.id, inMovement);
        }

        final model = InventoryTransferModel(
          id: transferId,
          sourceFairId: sourceFairId,
          destinationFairId: destinationFairId,
          transferDateEpoch: now.millisecondsSinceEpoch,
          responsiblePartnerId: responsiblePartnerId,
          status: TransferStatus.completed.name,
          itemsJson: transfer.itemsJson,
          notes: notes,
          sourceMovementIds: sourceMovementIds,
          destinationMovementIds: destMovementIds,
          createdAtEpoch: now.millisecondsSinceEpoch,
          updatedAtEpoch: now.millisecondsSinceEpoch,
        );
        await dataSource.saveTransfer(model);

        return transfer.copyWith(
          sourceMovementIds: sourceMovementIds,
          destinationMovementIds: destMovementIds,
        );
      },
      rollbackWrites: (opId) async {
        for (final id in sourceMovementIds) {
          await db.stockMovements.delete(id);
        }
        for (final id in destMovementIds) {
          await db.stockMovements.delete(id);
        }
        for (final id in createdDestBookIds) {
          await db.books.delete(id);
        }
        await db.inventoryTransfers.delete(transferId);
      },
      onAlreadyCommitted: (existing) async {
        final existingTransfer = dataSource
            .getTransferById(transferId)
            ?.toEntity();
        if (existingTransfer != null) {
          return existingTransfer;
        }
        return transfer;
      },
    );
  }

  @override
  Future<List<InventoryTransfer>> getTransfersForFair(String fairId) async {
    return dataSource
        .getTransfersForFair(fairId)
        .map((m) => m.toEntity())
        .toList();
  }

  @override
  Future<InventoryTransfer> cancelTransfer({
    required String fairId,
    required String transferId,
    required String cancelledByUserId,
    String notes = '',
    required String clientRequestId,
  }) async {
    final transferModel = dataSource.getTransferById(transferId);
    if (transferModel == null) {
      throw ValidationException('Inventory transfer "$transferId" not found');
    }
    final transfer = transferModel.toEntity();
    if (transfer.status == TransferStatus.cancelled) {
      throw const ValidationException(
        'Inventory transfer is already cancelled / reversed.',
      );
    }

    final now = DateTime.now();
    final revSourceMoveIds = <String>[];
    final revDestMoveIds = <String>[];
    final destBookIds = <String>[];

    for (int i = 0; i < transfer.items.length; i++) {
      final item = transfer.items[i];
      revDestMoveIds.add('rev_dst_${transfer.id}_${i}_$clientRequestId');
      revSourceMoveIds.add('rev_src_${transfer.id}_${i}_$clientRequestId');

      String? destBookId;
      if (i < transfer.destinationMovementIds.length) {
        final destMove = db.stockMovements.get(
          transfer.destinationMovementIds[i],
        );
        if (destMove != null) {
          destBookId = destMove.bookId;
        }
      }
      if (destBookId == null) {
        for (final b in db.books.values) {
          if (b.fairId == transfer.destinationFairId) {
            if ((item.isbn.isNotEmpty &&
                    (b.isbn13 == item.isbn || b.isbn10 == item.isbn)) ||
                b.title.trim().toLowerCase() ==
                    item.bookTitle.trim().toLowerCase()) {
              destBookId = b.id;
              break;
            }
          }
        }
      }
      destBookId ??= item.bookId;
      destBookIds.add(destBookId);

      // Verify sufficient stock in destination fair to reverse
      final destMovements = db.stockMovements.values.where(
        (m) => m.fairId == transfer.destinationFairId && m.bookId == destBookId,
      );
      int destStock = 0;
      for (final m in destMovements) {
        final sign = m.toEntity().movementType.isAddition ? 1 : -1;
        destStock += m.quantity * sign;
      }
      if (destStock < item.quantity) {
        throw ValidationException(
          'Cannot reverse transfer: only $destStock copies remain in destination fair for "${item.bookTitle}", but ${item.quantity} copies are required to cancel.',
        );
      }
    }

    return await _coordinator.runCoordinatedOperation<InventoryTransfer>(
      fairId: transfer.sourceFairId,
      operationType: 'cancel_inventory_transfer',
      idempotencyKey: clientRequestId.isNotEmpty
          ? clientRequestId
          : 'cancel_$transferId',
      amountPaise: transfer.totalValuationPaise,
      primaryEntityId: transferId,
      payload: {
        'transferId': transferId,
        'revDestMoveIds': revDestMoveIds,
        'revSourceMoveIds': revSourceMoveIds,
        'cancelledByUserId': cancelledByUserId,
      },
      affectedBoxes: [db.stockMovements, db.inventoryTransfers],
      validateInvariants: () {},
      executeWrites: (opId) async {
        for (int i = 0; i < transfer.items.length; i++) {
          final item = transfer.items[i];
          final destBookId = destBookIds[i];
          final revDestMoveId = revDestMoveIds[i];
          final revSourceMoveId = revSourceMoveIds[i];

          // 1. Reversal stock deduction from destination fair
          final outMovement = StockMovementModel(
            id: revDestMoveId,
            fairId: transfer.destinationFairId,
            bookId: destBookId,
            quantity: item.quantity,
            movementType: StockMovementType.transferOut.name,
            referenceId: transferId,
            movementDateEpoch: now.millisecondsSinceEpoch,
            notes:
                '[REVERSAL] Reversal of Transfer $transferId by $cancelledByUserId',
            createdAtEpoch: now.millisecondsSinceEpoch,
          );
          await db.stockMovements.put(outMovement.id, outMovement);

          // 2. Reversal stock restoration into source fair
          final inMovement = StockMovementModel(
            id: revSourceMoveId,
            fairId: transfer.sourceFairId,
            bookId: item.bookId,
            quantity: item.quantity,
            movementType: StockMovementType.transferIn.name,
            referenceId: transferId,
            movementDateEpoch: now.millisecondsSinceEpoch,
            notes:
                '[REVERSAL] Restored from cancelled Transfer $transferId by $cancelledByUserId',
            createdAtEpoch: now.millisecondsSinceEpoch,
          );
          await db.stockMovements.put(inMovement.id, inMovement);
        }

        final updatedTransfer = transfer.copyWith(
          status: TransferStatus.cancelled,
          notes: '${transfer.notes} | CANCELLED by $cancelledByUserId: $notes',
          updatedAt: now,
        );
        await dataSource.saveTransfer(
          InventoryTransferModel.fromEntity(updatedTransfer),
        );
        return updatedTransfer;
      },
      rollbackWrites: (opId) async {
        for (final id in revDestMoveIds) {
          await db.stockMovements.delete(id);
        }
        for (final id in revSourceMoveIds) {
          await db.stockMovements.delete(id);
        }
      },
      onAlreadyCommitted: (existing) async {
        return dataSource.getTransferById(transferId)!.toEntity();
      },
    );
  }

  // --- 9. Settlement Profit Distribution Payout ---

  @override
  Future<void> payoutProfitDistribution({
    required String fairId,
    required String partnerId,
    required int amountPaise,
    required String sourceAccountId,
    required String paymentMethod,
    String notes = '',
    required String clientRequestId,
  }) async {
    if (amountPaise <= 0) {
      throw const ValidationException(
        'Payout amount must be greater than zero',
      );
    }
    final partner = db.partners.get(partnerId);
    if (partner == null) {
      throw ValidationException('Partner "$partnerId" not found');
    }
    final account = db.cashbookAccounts.get(sourceAccountId);
    if (account == null) {
      throw ValidationException('Source account "$sourceAccountId" not found');
    }
    if (account.currentBalancePaise < amountPaise) {
      throw ValidationException(
        'Insufficient balance in account "${account.accountName}". Balance: ₹${(account.currentBalancePaise / 100).toStringAsFixed(2)}, requested: ₹${(amountPaise / 100).toStringAsFixed(2)}',
      );
    }

    final settlements = await previewSettlement(fairId);
    final partnerSettlement = settlements.firstWhere(
      (s) => s.partnerId == partnerId,
      orElse: () => throw ValidationException(
        'Partner ${partner.fullName} has no active settlement position in fair.',
      ),
    );

    final remainingPayable = partnerSettlement.netPayablePaise;
    if (amountPaise > remainingPayable) {
      throw ValidationException(
        'Payout amount (₹${(amountPaise / 100).toStringAsFixed(2)}) exceeds partner remaining net settlement payable (₹${(remainingPayable / 100).toStringAsFixed(2)})',
      );
    }

    final paymentId = clientRequestId.isNotEmpty
        ? 'dist_pay_$clientRequestId'
        : _uuid.v4();
    final txId = clientRequestId.isNotEmpty
        ? 'dist_tx_$clientRequestId'
        : _uuid.v4();
    final now = DateTime.now();

    await _coordinator.runCoordinatedOperation<void>(
      fairId: fairId,
      operationType: 'partner_profit_distribution',
      idempotencyKey: clientRequestId,
      amountPaise: amountPaise,
      primaryEntityId: partnerId,
      secondaryEntityId: paymentId,
      sourceAccountId: sourceAccountId,
      payload: {
        'partnerId': partnerId,
        'paymentId': paymentId,
        'txId': txId,
        'accountId': sourceAccountId,
      },
      affectedBoxes: [
        db.accountTransactions,
        db.cashbookAccounts,
        db.paymentRecords,
      ],
      validateInvariants: () {
        if (amountPaise <= 0) {
          throw const ValidationException('Invalid payout amount');
        }
      },
      executeWrites: (opId) async {
        final tx = AccountTransactionModel(
          id: txId,
          fairId: fairId,
          accountId: sourceAccountId,
          transactionType: 'partner_profit_distribution',
          direction: 'debit',
          amountPaise: amountPaise,
          transactionDateEpoch: now.millisecondsSinceEpoch,
          referenceType: 'partner_profit_distribution',
          referenceId: paymentId,
          description:
              'Profit distribution payout to partner ${partner.fullName}',
          createdAtEpoch: now.millisecondsSinceEpoch,
        );
        await db.accountTransactions.put(tx.id, tx);

        final payment = PaymentRecordModel(
          id: paymentId,
          fairId: fairId,
          amountPaise: amountPaise,
          paymentMethod: paymentMethod,
          paymentDateEpoch: now.millisecondsSinceEpoch,
          accountId: sourceAccountId,
          recipientPartnerId: partnerId,
          relatedEntityType: 'partner_profit_distribution',
          relatedEntityId: partnerId,
          notes: notes,
          createdAtEpoch: now.millisecondsSinceEpoch,
        );
        await db.paymentRecords.put(payment.id, payment);

        final updatedAccount = account.copyWith(
          currentBalancePaise: account.currentBalancePaise - amountPaise,
          updatedAtEpoch: now.millisecondsSinceEpoch,
        );
        await db.cashbookAccounts.put(updatedAccount.id, updatedAccount);
      },
      rollbackWrites: (opId) async {},
      onAlreadyCommitted: (existing) async {},
    );
  }
}
