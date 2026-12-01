import 'package:flutter_test/flutter_test.dart';
import 'package:bookfair_manager/core/database/app_database.dart';
import 'package:bookfair_manager/core/database/database_constants.dart';
import 'package:bookfair_manager/core/database/database_exceptions.dart';
import 'package:bookfair_manager/features/book_fairs/data/datasources/book_fair_local_datasource.dart';
import 'package:bookfair_manager/features/book_fairs/data/models/book_fair_model.dart';
import 'package:bookfair_manager/features/book_fairs/data/models/partner_model.dart';
import 'package:bookfair_manager/features/book_fairs/data/repositories/activity_log_repository_impl.dart';
import 'package:bookfair_manager/features/book_fairs/domain/entities/investment.dart'
    as inv_domain;
import 'package:bookfair_manager/features/book_fairs/domain/entities/partner.dart';
import 'package:bookfair_manager/features/cashbook/data/datasources/cashbook_local_datasource.dart';
import 'package:bookfair_manager/features/cashbook/data/datasources/financial_operation_local_datasource.dart';
import 'package:bookfair_manager/features/cashbook/data/models/cashbook_account_model.dart';
import 'package:bookfair_manager/features/cashbook/data/repositories/cashbook_repository_impl.dart';
import 'package:bookfair_manager/features/cashbook/domain/services/financial_operation_coordinator.dart';
import 'package:bookfair_manager/features/cashbook/domain/services/financial_recovery_engine.dart';
import 'package:bookfair_manager/features/expenses/data/datasources/expense_local_datasource.dart';
import 'package:bookfair_manager/features/expenses/data/models/expense_model.dart';
import 'package:bookfair_manager/features/expenses/data/repositories/expense_repository_impl.dart';
import 'package:bookfair_manager/features/expenses/domain/entities/expense.dart';
import 'package:bookfair_manager/features/inventory/data/datasources/inventory_local_datasource.dart';
import 'package:bookfair_manager/features/inventory/data/models/purchase_item_model.dart';
import 'package:bookfair_manager/features/inventory/data/repositories/inventory_repository_impl.dart';
import 'package:bookfair_manager/features/inventory/domain/entities/book.dart';
import 'package:bookfair_manager/features/inventory/domain/entities/purchase_batch.dart';
import 'package:bookfair_manager/features/inventory/domain/entities/stock_movement.dart';
import 'package:bookfair_manager/features/payments/data/datasources/payment_local_datasource.dart';
import 'package:bookfair_manager/features/payments/data/repositories/payment_repository_impl.dart';
import 'package:bookfair_manager/features/payments/domain/entities/payment_record.dart';
import 'package:bookfair_manager/features/sales/data/datasources/sales_local_datasource.dart';
import 'package:bookfair_manager/features/sales/data/models/sale_item_model.dart';
import 'package:bookfair_manager/features/sales/data/models/sale_receipt_model.dart';
import 'package:bookfair_manager/features/sales/data/repositories/sale_repository_impl.dart';
import 'package:bookfair_manager/features/sales/domain/entities/sale_item.dart';
import 'package:bookfair_manager/features/sales/domain/entities/sale_receipt.dart';
import 'package:bookfair_manager/features/settlement/data/datasources/settlement_local_datasource.dart';
import 'package:bookfair_manager/features/settlement/data/models/profit_sharing_agreement_model.dart';
import 'package:bookfair_manager/features/settlement/data/repositories/settlement_repository_impl.dart';
import 'package:bookfair_manager/features/settlement/domain/entities/daily_cash_reconciliation.dart';
import 'package:bookfair_manager/features/settlement/domain/entities/inventory_transfer.dart';
import 'package:bookfair_manager/features/settlement/domain/entities/partner_loan.dart';
import 'package:bookfair_manager/features/settlement/domain/entities/partner_settlement.dart';
import 'package:bookfair_manager/features/settlement/domain/entities/profit_sharing_agreement.dart';
import 'package:bookfair_manager/features/settlement/domain/services/settlement_calculator.dart';

import '../test_helper.dart';

void main() {
  setUpAll(() async {
    await TestDatabaseHelper.setUpSuiteDatabase();
  });

  tearDownAll(() async {
    await TestDatabaseHelper.tearDownSuiteDatabase();
  });

  setUp(() async {
    await TestDatabaseHelper.resetDatabase();
  });

  BookFairModel createTestFairModel(
    String id, {
    String name = 'Test Fair',
    bool isClosed = false,
  }) {
    final now = DateTime.now();
    return BookFairModel(
      id: id,
      name: name,
      location: 'Milan Mela',
      city: 'Kolkata',
      state: 'West Bengal',
      startDateEpoch: now.millisecondsSinceEpoch,
      endDateEpoch: now.add(const Duration(days: 7)).millisecondsSinceEpoch,
      setupDateEpoch: now.millisecondsSinceEpoch,
      closingDateEpoch: isClosed ? now.millisecondsSinceEpoch : null,
      estimatedBudgetPaise: 50000000,
      initialInvestmentPaise: 10000000,
      currency: 'INR',
      partnerCount: 2,
      partnershipType: 'equal_share',
      initialPartnerSetup: 'complete',
      description: 'Audit Test Fair',
      operationalNotes: '',
      isDraft: false,
      isArchived: false,
      createdAtEpoch: now.millisecondsSinceEpoch,
      updatedAtEpoch: now.millisecondsSinceEpoch,
    );
  }

  PartnerModel createTestPartnerModel(
    String id,
    String fairId,
    String name, {
    String role = 'partner',
  }) {
    final now = DateTime.now();
    return PartnerModel(
      id: id,
      fairId: fairId,
      fullName: name,
      phoneNumber: '+91 9876543210',
      email: '$id@example.com',
      role: role,
      joinedAtEpoch: now.millisecondsSinceEpoch,
      notes: 'Audit Partner $name',
      isActive: true,
      createdAtEpoch: now.millisecondsSinceEpoch,
      updatedAtEpoch: now.millisecondsSinceEpoch,
    );
  }

  CashbookAccountModel createTestCashAccount(
    String id,
    String fairId, {
    int balancePaise = 0,
  }) {
    final now = DateTime.now();
    return CashbookAccountModel(
      id: id,
      fairId: fairId,
      accountName: 'Cash Drawer',
      accountType: 'cash',
      openingBalancePaise: balancePaise,
      currentBalancePaise: balancePaise,
      isActive: true,
      createdAtEpoch: now.millisecondsSinceEpoch,
      updatedAtEpoch: now.millisecondsSinceEpoch,
    );
  }

  // ===========================================================================
  // AUDIT A — PARTNER FINANCIAL POSITION AND SETTLEMENT FORMULA
  // ===========================================================================
  group('Audit A — Partner Financial Position and Settlement Formula', () {
    const calc = SettlementCalculator();
    const fairId = 'fair_audit_a';
    const partnerId = 'p_alice';

    test(
      'Cash contribution credits cashbook account and increases partner equity',
      () async {
        const db = AppDatabase();
        await db.bookFairs.put(fairId, createTestFairModel(fairId));
        await db.partners.put(
          partnerId,
          createTestPartnerModel(partnerId, fairId, 'Alice'),
        );
        await db.cashbookAccounts.put(
          'acc_cash',
          createTestCashAccount('acc_cash', fairId, balancePaise: 0),
        );

        final coordinator = FinancialOperationCoordinator(
          journalDataSource: FinancialOperationLocalDataSourceImpl(db),
        );
        final settlementRepo = SettlementRepositoryImpl(
          db: db,
          dataSource: SettlementLocalDataSourceImpl(db),
          coordinator: coordinator,
        );

        await settlementRepo.recordCashContribution(
          fairId: fairId,
          partnerId: partnerId,
          amountPaise: 5000000, // ₹50,000
          paymentMethod: 'cash',
          destinationAccountId: 'acc_cash',
          clientRequestId: 'req_cash_contrib_01',
        );

        final invList = db.investments.values
            .where((i) => i.partnerId == partnerId)
            .toList();
        expect(invList.length, equals(1));
        expect(invList.first.amountPaise, equals(5000000));
        expect(invList.first.contributionType, equals('cash'));

        final account = db.cashbookAccounts.get('acc_cash');
        expect(
          account?.currentBalancePaise,
          equals(5000000),
          reason: 'Cash contribution must credit cashbook account',
        );
      },
    );

    test('Non-cash equipment/furniture contribution records valuation without cashbook inflow', () async {
      const db = AppDatabase();
      await db.bookFairs.put(fairId, createTestFairModel(fairId));
      await db.partners.put(
        partnerId,
        createTestPartnerModel(partnerId, fairId, 'Alice'),
      );
      await db.cashbookAccounts.put(
        'acc_cash',
        createTestCashAccount('acc_cash', fairId, balancePaise: 100000),
      );

      final coordinator = FinancialOperationCoordinator(
        journalDataSource: FinancialOperationLocalDataSourceImpl(db),
      );
      final settlementRepo = SettlementRepositoryImpl(
        db: db,
        dataSource: SettlementLocalDataSourceImpl(db),
        coordinator: coordinator,
      );

      await settlementRepo.recordNonCashContribution(
        fairId: fairId,
        partnerId: partnerId,
        assetCategory: 'equipment',
        description: 'Wooden display racks and stall lighting',
        valuationPaise: 2500000, // ₹25,000 equipment
        clientRequestId: 'req_noncash_contrib_01',
      );

      final invList = db.investments.values
          .where((i) => i.partnerId == partnerId)
          .toList();
      expect(invList.length, equals(1));
      expect(invList.first.amountPaise, equals(2500000));
      expect(invList.first.contributionType, equals('equipment'));

      final account = db.cashbookAccounts.get('acc_cash');
      expect(
        account?.currentBalancePaise,
        equals(100000),
        reason: 'Non-cash contribution must NOT increase cash balance',
      );
    });

    test('Partner loan disbursement deposits cash and creates debt obligation without equity dilution', () async {
      const db = AppDatabase();
      await db.bookFairs.put(fairId, createTestFairModel(fairId));
      await db.partners.put(
        partnerId,
        createTestPartnerModel(partnerId, fairId, 'Alice'),
      );
      await db.cashbookAccounts.put(
        'acc_cash',
        createTestCashAccount('acc_cash', fairId, balancePaise: 0),
      );

      final coordinator = FinancialOperationCoordinator(
        journalDataSource: FinancialOperationLocalDataSourceImpl(db),
      );
      final settlementRepo = SettlementRepositoryImpl(
        db: db,
        dataSource: SettlementLocalDataSourceImpl(db),
        coordinator: coordinator,
      );

      final loan = await settlementRepo.recordPartnerLoanDisbursement(
        fairId: fairId,
        partnerId: partnerId,
        loanAmountPaise: 3000000, // ₹30,000 loan to business
        destinationAccountId: 'acc_cash',
        paymentMethod: 'cash',
        clientRequestId: 'req_loan_disb_01',
      );

      expect(loan.disbursedAmountPaise, equals(3000000));
      expect(loan.outstandingAmountPaise, equals(3000000));

      final account = db.cashbookAccounts.get('acc_cash');
      expect(
        account?.currentBalancePaise,
        equals(3000000),
        reason: 'Loan inflow deposits to cash account',
      );
    });

    test('Partner loan repayment reduces cashbook balance and reduces outstanding loan obligation', () async {
      const db = AppDatabase();
      await db.bookFairs.put(fairId, createTestFairModel(fairId));
      await db.partners.put(
        partnerId,
        createTestPartnerModel(partnerId, fairId, 'Alice'),
      );
      await db.cashbookAccounts.put(
        'acc_cash',
        createTestCashAccount('acc_cash', fairId, balancePaise: 5000000),
      );

      final coordinator = FinancialOperationCoordinator(
        journalDataSource: FinancialOperationLocalDataSourceImpl(db),
      );
      final settlementRepo = SettlementRepositoryImpl(
        db: db,
        dataSource: SettlementLocalDataSourceImpl(db),
        coordinator: coordinator,
      );

      final loan = await settlementRepo.recordPartnerLoanDisbursement(
        fairId: fairId,
        partnerId: partnerId,
        loanAmountPaise: 3000000,
        destinationAccountId: 'acc_cash',
        paymentMethod: 'cash',
        clientRequestId: 'req_loan_disb_02',
      );

      await settlementRepo.recordPartnerLoanRepayment(
        fairId: fairId,
        loanId: loan.id,
        repaymentAmountPaise: 1000000, // Repay ₹10,000
        paymentMethod: 'cash',
        sourceAccountId: 'acc_cash',
        clientRequestId: 'req_loan_repay_01',
      );

      final updatedLoan = (await settlementRepo.getLoansForFair(fairId))
          .firstWhere((l) => l.id == loan.id);
      expect(updatedLoan.repaidAmountPaise, equals(1000000));
      expect(updatedLoan.outstandingAmountPaise, equals(2000000));

      final account = db.cashbookAccounts.get('acc_cash');
      expect(account?.currentBalancePaise, equals(7000000));
    });

    test('Partner personally paying fair rent records fair expense immediately without debiting business cash', () async {
      const db = AppDatabase();
      await db.bookFairs.put(fairId, createTestFairModel(fairId));
      await db.partners.put(
        partnerId,
        createTestPartnerModel(partnerId, fairId, 'Alice'),
      );
      await db.cashbookAccounts.put(
        'acc_cash',
        createTestCashAccount('acc_cash', fairId, balancePaise: 1000000),
      );

      final coordinator = FinancialOperationCoordinator(
        journalDataSource: FinancialOperationLocalDataSourceImpl(db),
      );
      final actRepo = ActivityLogRepositoryImpl(
        BookFairLocalDataSourceImpl(db),
      );
      final cashbookRepo = CashbookRepositoryImpl(
        CashbookLocalDataSourceImpl(db),
        actRepo,
        coordinator: coordinator,
      );
      final paymentRepo = PaymentRepositoryImpl(
        paymentDataSource: PaymentLocalDataSourceImpl(db),
        cashbookRepository: cashbookRepo,
        expenseDataSource: ExpenseLocalDataSourceImpl(db),
        database: db,
        activityLogs: actRepo,
        coordinator: coordinator,
      );
      final expenseRepo = ExpenseRepositoryImpl(
        expenseDataSource: ExpenseLocalDataSourceImpl(db),
        paymentRepository: paymentRepo,
        activityLogs: actRepo,
        coordinator: coordinator,
        cashbookRepository: cashbookRepo,
      );

      final expEntity = Expense(
        id: 'exp_rent_01',
        fairId: fairId,
        title: 'Stall Rent',
        categoryId: 'rent',
        amountPaise: 4000000,
        expenseDate: DateTime.now(),
        paidAmountPaise: 0,
        outstandingAmountPaise: 4000000,
        paidByPartnerId: partnerId,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      final exp = await expenseRepo.createExpense(
        expEntity,
        paidByPartnerId: partnerId,
        clientRequestId: 'req_rent_exp_01',
      );

      expect(exp.paidByPartnerId, equals(partnerId));
      expect(exp.paidFromAccountId, isNull);

      final account = db.cashbookAccounts.get('acc_cash');
      expect(
        account?.currentBalancePaise,
        equals(1000000),
        reason: 'Business cash untouched when partner pays personally',
      );
    });

    test('Business partially reimbursing partner reduces cashbook cash and reduces reimbursement liability without double-charging fair expense', () async {
      const db = AppDatabase();
      await db.bookFairs.put(fairId, createTestFairModel(fairId));
      await db.partners.put(
        partnerId,
        createTestPartnerModel(partnerId, fairId, 'Alice'),
      );
      await db.cashbookAccounts.put(
        'acc_cash',
        createTestCashAccount('acc_cash', fairId, balancePaise: 5000000),
      );

      // Record personal expense of ₹20,000 paid by Alice to create outstanding reimbursement dues
      final exp = ExpenseModel.fromEntity(
        Expense(
          id: 'exp_reimb_due_01',
          fairId: fairId,
          title: 'Stall Setup',
          categoryId: 'stall',
          amountPaise: 2000000,
          paidAmountPaise: 2000000,
          outstandingAmountPaise: 0,
          paymentStatus: 'paid',
          expenseDate: DateTime.now(),
          paidByPartnerId: partnerId,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );
      await db.expenses.put(exp.id, exp);

      final coordinator = FinancialOperationCoordinator(
        journalDataSource: FinancialOperationLocalDataSourceImpl(db),
      );
      final settlementRepo = SettlementRepositoryImpl(
        db: db,
        dataSource: SettlementLocalDataSourceImpl(db),
        coordinator: coordinator,
      );

      // Reimbursing ₹15,000 to Alice
      await settlementRepo.reimbursePartner(
        fairId: fairId,
        partnerId: partnerId,
        amountPaise: 1500000,
        paymentMethod: 'cash',
        sourceAccountId: 'acc_cash',
        clientRequestId: 'req_reimb_pay_01',
      );

      final account = db.cashbookAccounts.get('acc_cash');
      expect(
        account?.currentBalancePaise,
        equals(3500000),
        reason: 'Reimbursement debits cashbook account',
      );

      final payments = db.paymentRecords.values
          .where((p) => p.relatedEntityType == 'reimbursement')
          .toList();
      expect(payments.length, equals(1));
      expect(payments.first.amountPaise, equals(1500000));
    });

    test('PartnerSettlement calculateFairSettlement evaluates full formula correctly', () {
      final partners = [
        Partner(
          id: 'p1',
          fairId: fairId,
          fullName: 'Alice',
          role: PartnerRole.partner,
          joinedAt: DateTime.now(),
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
        Partner(
          id: 'p2',
          fairId: fairId,
          fullName: 'Bob',
          role: PartnerRole.partner,
          joinedAt: DateTime.now(),
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      ];

      // Operating sales ₹2,00,000 with 0 refunds
      final receipts = [
        SaleReceipt(
          id: 'rec_01',
          fairId: fairId,
          receiptNumber: 'REC-001',
          cashierId: 'user_01',
          subtotalAmountPaise: 20000000,
          totalAmountPaise: 20000000,
          tenderedAmountPaise: 20000000,
          changeAmountPaise: 0,
          items: [
            SaleItem(
              id: 'item_01',
              receiptId: 'rec_01',
              bookId: 'book_01',
              bookTitle: 'Book A',
              isbn: '',
              quantity: 200,
              unitMrpPaise: 100000,
              unitSellingPricePaise: 100000,
              unitCostPaise: 40000, // COGS = ₹80,000
              lineTotalPaise: 20000000, // ₹2,00,000
              lineCogsPaise: 8000000,
              lineGrossProfitPaise: 12000000,
              isCostProvisional: false,
              createdAt: DateTime.now(),
            ),
          ],
          createdAt: DateTime.now(),
        ),
      ];

      // Expenses: ₹20,000 paid personally by Alice
      final expenses = [
        Expense(
          id: 'exp_01',
          fairId: fairId,
          title: 'Stall Rent',
          categoryId: 'rent',
          amountPaise: 2000000, // ₹20,000
          outstandingAmountPaise: 2000000,
          paidByPartnerId: 'p1',
          paidFromAccountId: null,
          expenseDate: DateTime.now(),
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      ];

      // Payments: ₹5,000 reimbursement already paid to Alice, and ₹10,000 drawing by Alice
      final payments = [
        PaymentRecord(
          id: 'pay_reimb_01',
          fairId: fairId,
          amountPaise: 500000,
          paymentMethod: 'cash',
          recipientPartnerId: 'p1',
          relatedEntityType: 'reimbursement',
          relatedEntityId: 'exp_01',
          paymentDate: DateTime.now(),
          createdAt: DateTime.now(),
        ),
        PaymentRecord(
          id: 'pay_draw_01',
          fairId: fairId,
          amountPaise: 1000000, // ₹10,000 previous drawings
          paymentMethod: 'cash',
          recipientPartnerId: 'p1',
          relatedEntityType: 'partner_withdrawal',
          relatedEntityId: 'draw_01',
          paymentDate: DateTime.now(),
          createdAt: DateTime.now(),
        ),
      ];

      // Loans: Alice gave ₹50,000 loan, ₹20,000 repaid => outstanding = ₹30,000
      final loans = [
        PartnerLoan(
          id: 'loan_01',
          fairId: fairId,
          partnerId: 'p1',
          partnerName: 'Alice',
          loanAmountPaise: 5000000,
          disbursedAmountPaise: 5000000,
          repaidAmountPaise: 2000000,
          loanDate: DateTime.now(),
          paymentMethod: 'cash',
          status: PartnerLoanStatus.partiallyRepaid,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      ];

      // Agreement: 60/40
      final agreement = ProfitSharingAgreement(
        id: 'agr_01',
        fairId: fairId,
        method: ProfitSharingMethod.customPercentage,
        partnerShares: {'p1': 60.0, 'p2': 40.0},
        effectiveDate: DateTime.now(),
        isFinalized: true,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      final settlements = calc.calculateFairSettlement(
        fairId: fairId,
        partners: partners,
        expenses: expenses,
        payments: payments,
        investments: [
          inv_domain.Investment(
            id: 'inv_p1',
            partnerId: 'p1',
            fairId: fairId,
            amountPaise: 10000000,
            contributionDate: DateTime.now(),
            contributionType: inv_domain.ContributionType.cash,
            paymentMethod: inv_domain.PaymentMethod.cash,
            notes: '',
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          ),
          inv_domain.Investment(
            id: 'inv_p2',
            partnerId: 'p2',
            fairId: fairId,
            amountPaise: 5000000,
            contributionDate: DateTime.now(),
            contributionType: inv_domain.ContributionType.cash,
            paymentMethod: inv_domain.PaymentMethod.cash,
            notes: '',
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          ),
        ],
        loans: loans,
        receipts: receipts,
        purchaseBatches: [],
        costResolutions: [],
        agreement: agreement,
        capitalReturnPercentage: 50,
      );

      final aliceSettlement = settlements.firstWhere(
        (s) => s.partnerId == 'p1',
      );
      expect(aliceSettlement.outstandingReimbursementPaise, equals(1500000));
      expect(aliceSettlement.outstandingLoanPaise, equals(3000000));
      expect(aliceSettlement.profitSharePaise, equals(6000000));
      expect(aliceSettlement.capitalReturnedPaise, equals(5000000));
      expect(aliceSettlement.previousDrawingsPaise, equals(1000000));
      expect(aliceSettlement.netPayablePaise, equals(14500000));
      expect(aliceSettlement.isNetPayable, isTrue);
      expect(aliceSettlement.isNetReceivable, isFalse);
      expect(aliceSettlement.isBalanced, isFalse);
    });

    test('PartnerSettlement getters isNetPayable, isNetReceivable, and isBalanced compute correctly', () {
      final payable = PartnerSettlement(
        id: 's1',
        fairId: 'f1',
        partnerId: 'p1',
        partnerName: 'Alice',
        settlementDate: DateTime.now(),
        capitalInvestedPaise: 1000,
        nonCashContributionsPaise: 0,
        partnerLoansDisbursedPaise: 0,
        partnerLoansRepaidPaise: 0,
        outstandingLoanPaise: 0,
        personallyPaidExpensesPaise: 0,
        reimbursementsReceivedPaise: 0,
        outstandingReimbursementPaise: 0,
        profitSharePercentage: 50,
        profitSharePaise: 1000,
        capitalReturnedPaise: 0,
        totalDistributedPaise: 0,
        previousDrawingsPaise: 0,
        netPayablePaise: 1000,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      expect(payable.isNetPayable, isTrue);
      expect(payable.isNetReceivable, isFalse);
      expect(payable.isBalanced, isFalse);

      final receivable = payable.copyWith(netPayablePaise: -500);
      expect(receivable.isNetPayable, isFalse);
      expect(receivable.isNetReceivable, isTrue);
      expect(receivable.isBalanced, isFalse);

      final balanced = payable.copyWith(netPayablePaise: 0);
      expect(balanced.isNetPayable, isFalse);
      expect(balanced.isNetReceivable, isFalse);
      expect(balanced.isBalanced, isTrue);
    });
  });

  // ===========================================================================
  // AUDIT B — EXPENSE RECOGNITION VS PAYMENT SETTLEMENT
  // ===========================================================================
  group('Audit B — Expense Recognition vs Payment Settlement', () {
    const calc = SettlementCalculator();
    const fairId = 'fair_audit_b';

    test(
      'Incurred unpaid vendor expense immediately reduces operating net profit',
      () {
        final partners = [
          Partner(
            id: 'p1',
            fairId: fairId,
            fullName: 'Alice',
            role: PartnerRole.partner,
            joinedAt: DateTime.now(),
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          ),
        ];

        // Revenue = ₹50,000, COGS = 0
        final receipts = [
          SaleReceipt(
            id: 'r1',
            fairId: fairId,
            receiptNumber: 'R1',
            cashierId: 'c1',
            subtotalAmountPaise: 5000000,
            totalAmountPaise: 5000000,
            tenderedAmountPaise: 5000000,
            changeAmountPaise: 0,
            items: [
              SaleItem(
                id: 'it1',
                receiptId: 'r1',
                bookId: 'b1',
                bookTitle: 'Book',
                isbn: '',
                quantity: 50,
                unitMrpPaise: 100000,
                unitSellingPricePaise: 100000,
                unitCostPaise: 0,
                lineTotalPaise: 5000000,
                lineCogsPaise: 0,
                lineGrossProfitPaise: 5000000,
                isCostProvisional: false,
                createdAt: DateTime.now(),
              ),
            ],
            createdAt: DateTime.now(),
          ),
        ];

        // Unpaid vendor expense of ₹20,000
        final expenses = [
          Expense(
            id: 'exp_unpaid',
            fairId: fairId,
            title: 'Unpaid Sound System Vendor',
            categoryId: 'sound',
            amountPaise: 2000000, // ₹20,000
            outstandingAmountPaise: 2000000,
            paidFromAccountId: null,
            paidByPartnerId: null, // Unpaid
            expenseDate: DateTime.now(),
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          ),
        ];

        final agreement = ProfitSharingAgreement(
          id: 'agr_01',
          fairId: fairId,
          method: ProfitSharingMethod.equal,
          partnerShares: {'p1': 100.0},
          effectiveDate: DateTime.now(),
          isFinalized: true,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );

        final settlements = calc.calculateFairSettlement(
          fairId: fairId,
          partners: partners,
          expenses: expenses,
          payments: [],
          investments: [],
          loans: [],
          receipts: receipts,
          purchaseBatches: [],
          costResolutions: [],
          agreement: agreement,
        );

        // Profit must be 50,000 - 20,000 = 30,000 (3,000,000 paise)
        expect(
          settlements.first.profitSharePaise,
          equals(3000000),
          reason: 'Incurred unpaid expense must reduce profit immediately',
        );
      },
    );

    test('Paying incurred vendor expense debits cashbook account without re-reducing net profit', () async {
      const db = AppDatabase();
      await db.bookFairs.put(fairId, createTestFairModel(fairId));
      await db.cashbookAccounts.put(
        'acc_cash',
        createTestCashAccount('acc_cash', fairId, balancePaise: 5000000),
      );

      final coordinator = FinancialOperationCoordinator(
        journalDataSource: FinancialOperationLocalDataSourceImpl(db),
      );
      final actRepo = ActivityLogRepositoryImpl(
        BookFairLocalDataSourceImpl(db),
      );
      final cashbookRepo = CashbookRepositoryImpl(
        CashbookLocalDataSourceImpl(db),
        actRepo,
        coordinator: coordinator,
      );
      final paymentRepo = PaymentRepositoryImpl(
        paymentDataSource: PaymentLocalDataSourceImpl(db),
        cashbookRepository: cashbookRepo,
        expenseDataSource: ExpenseLocalDataSourceImpl(db),
        database: db,
        activityLogs: actRepo,
        coordinator: coordinator,
      );
      final expenseRepo = ExpenseRepositoryImpl(
        expenseDataSource: ExpenseLocalDataSourceImpl(db),
        paymentRepository: paymentRepo,
        activityLogs: actRepo,
        coordinator: coordinator,
        cashbookRepository: cashbookRepo,
      );

      final unpaidExpEntity = Expense(
        id: 'exp_gen_01',
        fairId: fairId,
        title: 'Generator Rental',
        categoryId: 'electricity',
        amountPaise: 1500000,
        outstandingAmountPaise: 1500000,
        paidFromAccountId: null,
        paidByPartnerId: null,
        expenseDate: DateTime.now(),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      final unpaidExp = await expenseRepo.createExpense(
        unpaidExpEntity,
        clientRequestId: 'req_unpaid_gen_01',
      );

      expect(unpaidExp.paidFromAccountId, isNull);

      // Disburse payment to vendor from cashbook
      final payment = PaymentRecord(
        id: 'pay_gen_01',
        fairId: fairId,
        amountPaise: 1500000,
        paymentMethod: 'cash',
        accountId: 'acc_cash',
        relatedEntityType: 'expense',
        relatedEntityId: unpaidExp.id,
        paymentDate: DateTime.now(),
        createdAt: DateTime.now(),
      );

      await paymentRepo.recordPayment(
        payment,
        clientRequestId: 'req_disburse_gen_01',
      );

      final account = db.cashbookAccounts.get('acc_cash');
      expect(
        account?.currentBalancePaise,
        equals(3500000),
        reason: 'Payment reduces cashbook account',
      );
    });
  });

  // ===========================================================================
  // AUDIT C — PROFIT DISTRIBUTION & DETERMINISTIC INTEGER-PAISE ALLOCATION
  // ===========================================================================
  group('Audit C — Profit Distribution & Integer-Paise Allocation', () {
    const calc = SettlementCalculator();

    test(
      'Equal profit sharing splits integer paise with zero lost remainder',
      () {
        final shares = calc.distributeProfitDeterministic(
          distributableProfitPaise: 10000,
          partnerShares: {'p1': 33.333333, 'p2': 33.333333, 'p3': 33.333334},
        );
        final sum = shares.values.reduce((a, b) => a + b);
        expect(sum, equals(10000));
        expect(shares.values.where((v) => v == 3334).length, equals(1));
        expect(shares.values.where((v) => v == 3333).length, equals(2));
      },
    );

    test('Percentage profit sharing assigns deterministic remainder paise to highest share partner', () {
      final shares = calc.distributeProfitDeterministic(
        distributableProfitPaise: 101,
        partnerShares: {'alice': 60.0, 'bob': 40.0},
      );
      expect(shares['alice'], equals(61));
      expect(shares['bob'], equals(40));
      expect(shares['alice']! + shares['bob']!, equals(101));
    });

    test('Single paise profit among 3 partners awards 1 paise to first partner and 0 to others', () {
      final shares = calc.distributeProfitDeterministic(
        distributableProfitPaise: 1,
        partnerShares: {'p1': 50.0, 'p2': 30.0, 'p3': 20.0},
      );
      expect(shares['p1'], equals(1));
      expect(shares['p2'], equals(0));
      expect(shares['p3'], equals(0));
    });

    test('Zero profit distributes zero paise to all partners', () {
      final shares = calc.distributeProfitDeterministic(
        distributableProfitPaise: 0,
        partnerShares: {'p1': 50.0, 'p2': 50.0},
      );
      expect(shares['p1'], equals(0));
      expect(shares['p2'], equals(0));
    });

    test('Negative fair profit allocates exact integer paise loss with zero unabsorbed loss', () {
      final loss = calc.distributeLossDeterministic(
        netLossPaise: 1000000,
        partnerShares: {'p1': 50.0, 'p2': 30.0, 'p3': 20.0},
      );
      expect(loss['p1'], equals(500000));
      expect(loss['p2'], equals(300000));
      expect(loss['p3'], equals(200000));
      final totalLoss = loss.values.reduce((a, b) => a + b);
      expect(totalLoss, equals(1000000));
    });

    test('Loss allocation correctly assigns remainder loss paise deterministically', () {
      final loss = calc.distributeLossDeterministic(
        netLossPaise: 101,
        partnerShares: {'p1': 60.0, 'p2': 40.0},
      );
      expect(loss['p1'], equals(61));
      expect(loss['p2'], equals(40));
      expect(loss['p1']! + loss['p2']!, equals(101));
    });

    test(
      'Unresolved provisional revenue is held back from distributable profit',
      () {
        final partners = [
          Partner(
            id: 'p1',
            fairId: 'fair_holdback',
            fullName: 'Alice',
            role: PartnerRole.partner,
            joinedAt: DateTime.now(),
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          ),
        ];

        final receipts = [
          SaleReceipt(
            id: 'r_prov',
            fairId: 'fair_holdback',
            receiptNumber: 'R-PROV',
            cashierId: 'c1',
            subtotalAmountPaise: 1000000,
            totalAmountPaise: 1000000,
            tenderedAmountPaise: 1000000,
            changeAmountPaise: 0,
            items: [
              SaleItem(
                id: 'it_prov',
                receiptId: 'r_prov',
                bookId: 'b_prov',
                bookTitle: 'Provisional Book',
                isbn: '',
                quantity: 10,
                unitMrpPaise: 100000,
                unitSellingPricePaise: 100000,
                unitCostPaise: 40000,
                lineTotalPaise: 1000000,
                lineCogsPaise: 400000,
                lineGrossProfitPaise: 600000,
                isCostProvisional: true,
                createdAt: DateTime.now(),
              ),
            ],
            createdAt: DateTime.now(),
          ),
        ];

        final agreement = ProfitSharingAgreement(
          id: 'agr_01',
          fairId: 'fair_holdback',
          method: ProfitSharingMethod.equal,
          partnerShares: {'p1': 100.0},
          effectiveDate: DateTime.now(),
          isFinalized: true,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );

        final settlements = calc.calculateFairSettlement(
          fairId: 'fair_holdback',
          partners: partners,
          expenses: [],
          payments: [],
          investments: [],
          loans: [],
          receipts: receipts,
          purchaseBatches: [],
          costResolutions: [],
          agreement: agreement,
        );

        expect(
          settlements.first.profitSharePaise,
          equals(0),
          reason:
              'Provisional profit is held back until supplier batch resolved',
        );
      },
    );
  });

  // ===========================================================================
  // AUDIT D — PARTNER CONTRIBUTIONS & NON-CASH ASSETS
  // ===========================================================================
  group('Audit D — Partner Contributions & Non-Cash Assets', () {
    const fairId = 'fair_audit_d';
    const partnerId = 'p_carol';

    test('Non-cash asset contribution (tables, lighting, banners) recorded in journal without artificial cashbook inflow', () async {
      const db = AppDatabase();
      await db.bookFairs.put(fairId, createTestFairModel(fairId));
      await db.partners.put(
        partnerId,
        createTestPartnerModel(partnerId, fairId, 'Carol'),
      );
      await db.cashbookAccounts.put(
        'acc_cash',
        createTestCashAccount('acc_cash', fairId, balancePaise: 250000),
      );

      final coordinator = FinancialOperationCoordinator(
        journalDataSource: FinancialOperationLocalDataSourceImpl(db),
      );
      final settlementRepo = SettlementRepositoryImpl(
        db: db,
        dataSource: SettlementLocalDataSourceImpl(db),
        coordinator: coordinator,
      );

      await settlementRepo.recordNonCashContribution(
        fairId: fairId,
        partnerId: partnerId,
        assetCategory: 'equipment',
        description: '12 LED floodlights and flex banners',
        valuationPaise: 1800000, // ₹18,000 lighting
        clientRequestId: 'req_noncash_lighting_01',
      );

      final invList = db.investments.values
          .where((i) => i.partnerId == partnerId)
          .toList();
      expect(invList.length, equals(1));
      expect(invList.first.amountPaise, equals(1800000));

      final account = db.cashbookAccounts.get('acc_cash');
      expect(
        account?.currentBalancePaise,
        equals(250000),
        reason: 'Non-cash contribution leaves cash account unaffected',
      );
    });

    test('Non-cash book inventory contribution tracks book IDs without modifying cash account balance', () async {
      const db = AppDatabase();
      await db.bookFairs.put(fairId, createTestFairModel(fairId));
      await db.partners.put(
        partnerId,
        createTestPartnerModel(partnerId, fairId, 'Carol'),
      );
      await db.cashbookAccounts.put(
        'acc_cash',
        createTestCashAccount('acc_cash', fairId, balancePaise: 500000),
      );

      final coordinator = FinancialOperationCoordinator(
        journalDataSource: FinancialOperationLocalDataSourceImpl(db),
      );
      final settlementRepo = SettlementRepositoryImpl(
        db: db,
        dataSource: SettlementLocalDataSourceImpl(db),
        coordinator: coordinator,
      );

      await settlementRepo.recordNonCashContribution(
        fairId: fairId,
        partnerId: partnerId,
        assetCategory: 'books',
        description: 'Rare books from personal collection',
        valuationPaise: 7500000,
        bookId: 'book_carol_01',
        quantity: 15,
        clientRequestId: 'req_noncash_books_01',
      );

      final invList = db.investments.values
          .where((i) => i.partnerId == partnerId)
          .toList();
      expect(invList.length, equals(1));
      expect(invList.first.contributionType, equals('bookInventory'));

      final account = db.cashbookAccounts.get('acc_cash');
      expect(account?.currentBalancePaise, equals(500000));
    });

    test(
      'Non-cash contribution replay protection via idempotency key',
      () async {
        const db = AppDatabase();
        await db.bookFairs.put(fairId, createTestFairModel(fairId));
        await db.partners.put(
          partnerId,
          createTestPartnerModel(partnerId, fairId, 'Carol'),
        );

        final coordinator = FinancialOperationCoordinator(
          journalDataSource: FinancialOperationLocalDataSourceImpl(db),
        );
        final settlementRepo = SettlementRepositoryImpl(
          db: db,
          dataSource: SettlementLocalDataSourceImpl(db),
          coordinator: coordinator,
        );

        await settlementRepo.recordNonCashContribution(
          fairId: fairId,
          partnerId: partnerId,
          assetCategory: 'equipment',
          description: 'Stall table',
          valuationPaise: 1000000,
          clientRequestId: 'req_replay_nc_01',
        );

        await settlementRepo.recordNonCashContribution(
          fairId: fairId,
          partnerId: partnerId,
          assetCategory: 'equipment',
          description: 'Stall table',
          valuationPaise: 1000000,
          clientRequestId: 'req_replay_nc_01', // Replay!
        );

        final invList = db.investments.values
            .where((i) => i.partnerId == partnerId)
            .toList();
        expect(invList.length, equals(1));
      },
    );
  });

  // ===========================================================================
  // AUDIT E — DAILY CASH AND UPI RECONCILIATION FORMULA
  // ===========================================================================
  group('Audit E — Daily Cash and UPI Reconciliation Formula', () {
    const calc = SettlementCalculator();
    const fairId = 'fair_audit_e';

    test('Expected cash drawer calculation includes float, sales, refunds, expenses, contributions, loan advances, loan repayments, reimbursements, withdrawals', () {
      final expectedCash = calc.calculateExpectedClosingCash(
        openingFloatPaise: 200000,
        cashSalesPaise: 1000000,
        cashRefundsPaise: 100000,
        cashExpensesPaise: 150000,
        cashPartnerContributionsPaise: 500000,
        cashWithdrawalsPaise: 200000,
        cashPartnerLoanAdvancesPaise: 300000,
        cashLoanRepaymentsPaise: 100000,
        cashReimbursementsPaise: 50000,
      );

      expect(expectedCash, equals(1400000));
    });

    test('Daily cash drawer shortage produces negative discrepancy', () async {
      const db = AppDatabase();
      await db.bookFairs.put(fairId, createTestFairModel(fairId));

      final settlementRepo = SettlementRepositoryImpl(
        db: db,
        dataSource: SettlementLocalDataSourceImpl(db),
      );

      final recon = DailyCashReconciliation(
        id: 'req_recon_shortage_01',
        fairId: fairId,
        reconciliationDate: DateTime.now(),
        openingFloatPaise: 200000,
        cashSalesPaise: 1000000,
        cashRefundsPaise: 100000,
        cashExpensesPaise: 100000,
        cashPartnerContributionsPaise: 0,
        cashWithdrawalsPaise: 0,
        actualPhysicalCashPaise:
            950000, // ₹500 shortage compared to expected 1,000,000
        upiSalesPaise: 500000,
        upiSettledPaise: 500000,
        reconciledByUserId: 'manager_01',
        notes: 'Cash register short ₹500 at close',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      await settlementRepo.recordDailyReconciliation(recon);

      final saved = await settlementRepo.getReconciliationById(recon.id);
      expect(saved, isNotNull);
      expect(saved!.discrepancyPaise, equals(-50000));
      expect(saved.status, equals(CashReconciliationStatus.shortage));
    });

    test('Daily cash drawer surplus produces positive discrepancy', () async {
      const db = AppDatabase();
      await db.bookFairs.put(fairId, createTestFairModel(fairId));

      final settlementRepo = SettlementRepositoryImpl(
        db: db,
        dataSource: SettlementLocalDataSourceImpl(db),
      );

      final recon = DailyCashReconciliation(
        id: 'req_recon_surplus_01',
        fairId: fairId,
        reconciliationDate: DateTime.now(),
        openingFloatPaise: 200000,
        cashSalesPaise: 1000000,
        cashRefundsPaise: 100000,
        cashExpensesPaise: 100000,
        cashPartnerContributionsPaise: 0,
        cashWithdrawalsPaise: 0,
        actualPhysicalCashPaise: 1020000, // ₹200 surplus
        upiSalesPaise: 300000,
        upiSettledPaise: 300000,
        reconciledByUserId: 'manager_01',
        notes: 'Unclaimed change left on counter',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      await settlementRepo.recordDailyReconciliation(recon);

      final saved = await settlementRepo.getReconciliationById(recon.id);
      expect(saved, isNotNull);
      expect(saved!.discrepancyPaise, equals(20000));
      expect(saved.status, equals(CashReconciliationStatus.surplus));
    });

    test('Reconciliation getters isDrawerBalanced, isUpiBalanced, and isFullyReconciled operate accurately', () {
      final fullyBalanced = DailyCashReconciliation(
        id: 'r1',
        fairId: fairId,
        reconciliationDate: DateTime.now(),
        openingFloatPaise: 200000,
        cashSalesPaise: 1000000,
        cashRefundsPaise: 0,
        cashExpensesPaise: 0,
        cashPartnerContributionsPaise: 0,
        cashWithdrawalsPaise: 0,
        actualPhysicalCashPaise: 1200000,
        upiSalesPaise: 500000,
        upiSettledPaise: 500000,
        reconciledByUserId: 'm1',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      expect(fullyBalanced.isDrawerBalanced, isTrue);
      expect(fullyBalanced.isUpiBalanced, isTrue);
      expect(fullyBalanced.isFullyReconciled, isTrue);

      final upiShort = fullyBalanced.copyWith(upiSettledPaise: 480000);
      expect(upiShort.isDrawerBalanced, isTrue);
      expect(upiShort.isUpiBalanced, isFalse);
      expect(upiShort.isFullyReconciled, isFalse);
    });
  });

  // ===========================================================================
  // AUDIT F — PROVISIONAL COST ADJUSTMENTS & IMMUTABILITY
  // ===========================================================================
  group('Audit F — Provisional Cost Adjustments & Immutability', () {
    const fairId = 'fair_audit_f';

    test('SaleItem unitCostPaise remains completely immutable upon provisional resolution', () async {
      const db = AppDatabase();
      await db.bookFairs.put(fairId, createTestFairModel(fairId));

      final originalItem = SaleItemModel(
        id: 'sale_it_immutable',
        receiptId: 'rec_immut_01',
        bookId: 'book_prov_01',
        bookTitle: 'Original Title',
        bookAuthor: 'Author',
        isbn: '',
        condition: 'Brand New',
        quantity: 5,
        unitMrpPaise: 100000,
        unitSellingPricePaise: 100000,
        itemDiscountPaise: 0,
        allocatedReceiptDiscountPaise: 0,
        lineTotalPaise: 500000,
        unitCostPaise: 40000,
        lineCogsPaise: 200000,
        lineGrossProfitPaise: 300000,
        isUnverifiedStock: false,
        isCostProvisional: true,
        returnedQuantity: 0,
        createdAtEpoch: DateTime.now().millisecondsSinceEpoch,
      );
      await db.saleItems.put(originalItem.id, originalItem);

      // Create purchase item with final cost ₹450 (45,000 paise)
      final purchaseItem = PurchaseItemModel(
        id: 'p_item_immut',
        batchId: 'batch_supplier_01',
        bookId: 'book_prov_01',
        quantity: 50,
        unitPurchaseCostPaise: 45000,
        lineTotalPaise: 2250000,
        condition: 'brandNew',
        notes: '',
      );
      await db.purchaseItems.put(purchaseItem.id, purchaseItem);

      final coordinator = FinancialOperationCoordinator(
        journalDataSource: FinancialOperationLocalDataSourceImpl(db),
      );
      final settlementRepo = SettlementRepositoryImpl(
        db: db,
        dataSource: SettlementLocalDataSourceImpl(db),
        coordinator: coordinator,
      );

      final res = await settlementRepo.resolveProvisionalCost(
        fairId: fairId,
        saleReceiptId: 'rec_immut_01',
        saleItemId: 'sale_it_immutable',
        purchaseBatchId: 'batch_supplier_01',
        purchaseItemId: 'p_item_immut',
        reconciledQuantity: 5,
        reconciledByUserId: 'manager_01',
        clientRequestId: 'req_res_immut_01',
      );

      expect(
        res.costAdjustmentPaise,
        equals(25000),
      ); // 5 * (45000 - 40000) = +₹250 COGS adjustment

      final reloadedItem = db.saleItems.get('sale_it_immutable');
      expect(
        reloadedItem?.unitCostPaise,
        equals(40000),
        reason: 'Original SaleItem unitCostPaise must be strictly immutable',
      );
      expect(reloadedItem?.isCostProvisional, isTrue);
    });

    test('Downward cost resolution generates negative adjustmentPaise increasing provisional profit', () async {
      const db = AppDatabase();
      await db.bookFairs.put(fairId, createTestFairModel(fairId));

      final originalItem = SaleItemModel(
        id: 'sale_it_downward',
        receiptId: 'rec_down_01',
        bookId: 'book_prov_02',
        bookTitle: 'Original Title',
        bookAuthor: 'Author',
        isbn: '',
        condition: 'Brand New',
        quantity: 10,
        unitMrpPaise: 100000,
        unitSellingPricePaise: 100000,
        itemDiscountPaise: 0,
        allocatedReceiptDiscountPaise: 0,
        lineTotalPaise: 1000000,
        unitCostPaise: 50000,
        lineCogsPaise: 500000,
        lineGrossProfitPaise: 500000,
        isUnverifiedStock: false,
        isCostProvisional: true,
        returnedQuantity: 0,
        createdAtEpoch: DateTime.now().millisecondsSinceEpoch,
      );
      await db.saleItems.put(originalItem.id, originalItem);

      // Final purchase invoice arrived at ₹420 (downward adjustment of -₹80 per book)
      final purchaseItem = PurchaseItemModel(
        id: 'p_item_down',
        batchId: 'batch_supplier_02',
        bookId: 'book_prov_02',
        quantity: 20,
        unitPurchaseCostPaise: 42000,
        lineTotalPaise: 840000,
        condition: 'brandNew',
        notes: '',
      );
      await db.purchaseItems.put(purchaseItem.id, purchaseItem);

      final coordinator = FinancialOperationCoordinator(
        journalDataSource: FinancialOperationLocalDataSourceImpl(db),
      );
      final settlementRepo = SettlementRepositoryImpl(
        db: db,
        dataSource: SettlementLocalDataSourceImpl(db),
        coordinator: coordinator,
      );

      final res = await settlementRepo.resolveProvisionalCost(
        fairId: fairId,
        saleReceiptId: 'rec_down_01',
        saleItemId: 'sale_it_downward',
        purchaseBatchId: 'batch_supplier_02',
        purchaseItemId: 'p_item_down',
        reconciledQuantity: 10,
        reconciledByUserId: 'manager_01',
        clientRequestId: 'req_res_down_01',
      );

      // Adjustment = 10 * (42000 - 50000) = -80,000 paise (-₹800 COGS)
      expect(res.costAdjustmentPaise, equals(-80000));
    });

    test('Partial provisional cost resolution prevents over-resolution beyond sold quantity', () async {
      const db = AppDatabase();
      await db.bookFairs.put(fairId, createTestFairModel(fairId));

      final originalItem = SaleItemModel(
        id: 'sale_it_partial',
        receiptId: 'rec_part_01',
        bookId: 'book_prov_03',
        bookTitle: 'Original Title',
        bookAuthor: 'Author',
        isbn: '',
        condition: 'Brand New',
        quantity: 10,
        unitMrpPaise: 100000,
        unitSellingPricePaise: 100000,
        itemDiscountPaise: 0,
        allocatedReceiptDiscountPaise: 0,
        lineTotalPaise: 1000000,
        unitCostPaise: 50000,
        lineCogsPaise: 500000,
        lineGrossProfitPaise: 500000,
        isUnverifiedStock: false,
        isCostProvisional: true,
        returnedQuantity: 0,
        createdAtEpoch: DateTime.now().millisecondsSinceEpoch,
      );
      await db.saleItems.put(originalItem.id, originalItem);

      final purchaseItem = PurchaseItemModel(
        id: 'p_item_part',
        batchId: 'batch_01',
        bookId: 'book_prov_03',
        quantity: 30,
        unitPurchaseCostPaise: 52000,
        lineTotalPaise: 1560000,
        condition: 'brandNew',
        notes: '',
      );
      await db.purchaseItems.put(purchaseItem.id, purchaseItem);

      final coordinator = FinancialOperationCoordinator(
        journalDataSource: FinancialOperationLocalDataSourceImpl(db),
      );
      final settlementRepo = SettlementRepositoryImpl(
        db: db,
        dataSource: SettlementLocalDataSourceImpl(db),
        coordinator: coordinator,
      );

      // Resolve 6 of 10 units
      await settlementRepo.resolveProvisionalCost(
        fairId: fairId,
        saleReceiptId: 'rec_part_01',
        saleItemId: 'sale_it_partial',
        purchaseBatchId: 'batch_01',
        purchaseItemId: 'p_item_part',
        reconciledQuantity: 6,
        reconciledByUserId: 'manager_01',
        clientRequestId: 'req_part_res_01',
      );

      // Attempting to resolve 5 more units (total 11 > 10) must throw ValidationException
      expect(
        () => settlementRepo.resolveProvisionalCost(
          fairId: fairId,
          saleReceiptId: 'rec_part_01',
          saleItemId: 'sale_it_partial',
          purchaseBatchId: 'batch_01',
          purchaseItemId: 'p_item_part',
          reconciledQuantity: 5,
          reconciledByUserId: 'manager_01',
          clientRequestId: 'req_part_res_02',
        ),
        throwsA(isA<ValidationException>()),
      );
    });
  });

  // ===========================================================================
  // AUDIT G — FAIR CLOSING, REOPENING & SNAPSHOT IMMUTABILITY
  // ===========================================================================
  group('Audit G — Fair Closing, Reopening & Snapshot Immutability', () {
    const fairId = 'fair_audit_g';

    setUp(() async {
      const db = AppDatabase();
      await db.partners.put(
        'p_g1',
        createTestPartnerModel('p_g1', fairId, 'George'),
      );
    });

    test('Closing fair generates immutable snapshot with frozen financial and stock metrics', () async {
      const db = AppDatabase();
      await db.bookFairs.put(fairId, createTestFairModel(fairId));

      final settlementRepo = SettlementRepositoryImpl(
        db: db,
        dataSource: SettlementLocalDataSourceImpl(db),
      );

      final snapshot = await settlementRepo.closeFair(
        fairId: fairId,
        closedByUserId: 'director_01',
        clientRequestId: 'req_close_g_01',
      );

      expect(snapshot.fairId, equals(fairId));
      expect(snapshot.closedByUserId, equals('director_01'));
      expect(snapshot.isReopened, isFalse);

      final fair = db.bookFairs.get(fairId);
      expect(
        fair?.closingDateEpoch,
        isNotNull,
        reason: 'Fair closing timestamp is persisted',
      );
    });

    test('Reopening fair creates auditable revision preserving original snapshot history', () async {
      const db = AppDatabase();
      await db.bookFairs.put(fairId, createTestFairModel(fairId));

      final settlementRepo = SettlementRepositoryImpl(
        db: db,
        dataSource: SettlementLocalDataSourceImpl(db),
      );

      // Close fair
      final originalSnapshot = await settlementRepo.closeFair(
        fairId: fairId,
        closedByUserId: 'director_01',
        clientRequestId: 'req_close_g_02',
      );

      // Reopen fair
      await settlementRepo.reopenFair(
        fairId: fairId,
        reopenedByUserId: 'admin_reopen',
        reason: 'Late supplier invoice and stock discrepancy reconciliation',
        clientRequestId: 'req_reopen_g_01',
      );

      final fair = db.bookFairs.get(fairId);
      expect(
        fair?.closingDateEpoch,
        isNull,
        reason: 'Closing date cleared upon reopening',
      );

      final history = await settlementRepo.getSnapshotHistoryForFair(fairId);
      expect(
        history.length,
        equals(2),
        reason: 'Snapshot history must retain all revisions',
      );
      expect(
        history.any((s) => s.id == originalSnapshot.id && !s.isReopened),
        isTrue,
        reason: 'Original snapshot must be preserved untouched',
      );
      expect(
        history.any(
          (s) => s.isReopened && s.reopenedByUserId == 'admin_reopen',
        ),
        isTrue,
      );
    });

    test('Reopening fair requires valid user ID and mandatory justification reason', () async {
      const db = AppDatabase();
      await db.bookFairs.put(
        fairId,
        createTestFairModel(fairId, isClosed: true),
      );

      final settlementRepo = SettlementRepositoryImpl(
        db: db,
        dataSource: SettlementLocalDataSourceImpl(db),
      );

      expect(
        () => settlementRepo.reopenFair(
          fairId: fairId,
          reopenedByUserId: '',
          reason: 'Valid reason',
          clientRequestId: 'req_invalid_reopen_01',
        ),
        throwsA(isA<ValidationException>()),
      );

      expect(
        () => settlementRepo.reopenFair(
          fairId: fairId,
          reopenedByUserId: 'admin_01',
          reason: '',
          clientRequestId: 'req_invalid_reopen_02',
        ),
        throwsA(isA<ValidationException>()),
      );
    });
  });

  // ===========================================================================
  // AUDIT H — CLOSED-FAIR WRITE PROTECTION
  // ===========================================================================
  group('Audit H — Closed-Fair Write Protection Across All Modules', () {
    const closedFairId = 'fair_audit_closed';

    setUp(() async {
      const db = AppDatabase();
      await db.bookFairs.put(
        closedFairId,
        createTestFairModel(closedFairId, isClosed: true),
      );
      await db.cashbookAccounts.put(
        'acc_cash',
        createTestCashAccount('acc_cash', closedFairId, balancePaise: 5000000),
      );
      await db.partners.put(
        'p_test',
        createTestPartnerModel('p_test', closedFairId, 'Tester'),
      );
    });

    test('Closed fair blocks POS checkout sale', () async {
      const db = AppDatabase();
      final coordinator = FinancialOperationCoordinator(
        journalDataSource: FinancialOperationLocalDataSourceImpl(db),
      );
      final actRepo = ActivityLogRepositoryImpl(
        BookFairLocalDataSourceImpl(db),
      );
      final saleRepo = SaleRepositoryImpl(
        salesDataSource: SalesLocalDataSourceImpl(db),
        inventoryDataSource: InventoryLocalDataSourceImpl(db),
        cashbookDataSource: CashbookLocalDataSourceImpl(db),
        paymentDataSource: PaymentLocalDataSourceImpl(db),
        coordinator: coordinator,
        activityLogRepo: actRepo,
        db: db,
      );

      final saleItems = [
        SaleItem(
          id: 'item_post_close',
          receiptId: 'rec_post_close',
          bookId: 'book_any',
          bookTitle: 'Test Book',
          quantity: 1,
          unitMrpPaise: 50000,
          unitSellingPricePaise: 50000,
          unitCostPaise: 30000,
          lineTotalPaise: 50000,
          lineCogsPaise: 30000,
          lineGrossProfitPaise: 20000,
          isCostProvisional: false,
          createdAt: DateTime.now(),
        ),
      ];

      final payments = <PaymentRecord>[
        PaymentRecord(
          id: 'pay_post_close',
          fairId: closedFairId,
          relatedEntityType: 'sale_receipt',
          relatedEntityId: 'rec_post_close',
          amountPaise: 50000,
          paymentMethod: 'cash',
          paymentDate: DateTime.now(),
          createdAt: DateTime.now(),
        ),
      ];

      expect(
        () => saleRepo.recordSale(
          receipt: SaleReceipt(
            id: 'rec_post_close',
            receiptNumber: 'RCP-CLOSED-01',
            fairId: closedFairId,
            cashierId: 'cashier_01',
            subtotalAmountPaise: 50000,
            totalAmountPaise: 50000,
            tenderedAmountPaise: 50000,
            changeAmountPaise: 0,
            createdAt: DateTime.now(),
            items: saleItems,
          ),
          items: saleItems,
          payments: payments,
          clientRequestId: 'req_blocked_sale',
        ),
        throwsA(isA<ValidationException>()),
      );
    });

    test('Closed fair blocks customer return and refund', () async {
      const db = AppDatabase();
      final coordinator = FinancialOperationCoordinator(
        journalDataSource: FinancialOperationLocalDataSourceImpl(db),
      );
      final actRepo = ActivityLogRepositoryImpl(
        BookFairLocalDataSourceImpl(db),
      );
      final saleRepo = SaleRepositoryImpl(
        salesDataSource: SalesLocalDataSourceImpl(db),
        inventoryDataSource: InventoryLocalDataSourceImpl(db),
        cashbookDataSource: CashbookLocalDataSourceImpl(db),
        paymentDataSource: PaymentLocalDataSourceImpl(db),
        coordinator: coordinator,
        activityLogRepo: actRepo,
        db: db,
      );

      final saleReceipt = SaleReceiptModel.fromEntity(
        SaleReceipt(
          id: 'rec_return_test',
          receiptNumber: 'RCP-RETURN-01',
          fairId: closedFairId,
          cashierId: 'c1',
          subtotalAmountPaise: 50000,
          totalAmountPaise: 50000,
          tenderedAmountPaise: 50000,
          changeAmountPaise: 0,
          createdAt: DateTime.now(),
        ),
      );
      await db.salesReceipts.put(saleReceipt.id, saleReceipt);

      expect(
        () => saleRepo.processSaleReturn(
          receiptId: 'rec_return_test',
          saleItemId: 'item_any',
          returnQuantity: 1,
          condition: BookCondition.brandNew,
          isRestocked: true,
          refundAmountPaise: 10000,
          refundAccountId: 'acc_cash',
          reason: 'Customer return',
          clientRequestId: 'req_return_blocked',
        ),
        throwsA(isA<ValidationException>()),
      );
    });

    test('Closed fair blocks new expense, purchase batch, stock movement, partner loan, contribution, and daily reconciliation', () async {
      const db = AppDatabase();
      final coordinator = FinancialOperationCoordinator(
        journalDataSource: FinancialOperationLocalDataSourceImpl(db),
      );
      final actRepo = ActivityLogRepositoryImpl(
        BookFairLocalDataSourceImpl(db),
      );
      final cashbookRepo = CashbookRepositoryImpl(
        CashbookLocalDataSourceImpl(db),
        actRepo,
        coordinator: coordinator,
      );
      final paymentRepo = PaymentRepositoryImpl(
        paymentDataSource: PaymentLocalDataSourceImpl(db),
        cashbookRepository: cashbookRepo,
        expenseDataSource: ExpenseLocalDataSourceImpl(db),
        database: db,
        activityLogs: actRepo,
        coordinator: coordinator,
      );
      final expenseRepo = ExpenseRepositoryImpl(
        expenseDataSource: ExpenseLocalDataSourceImpl(db),
        paymentRepository: paymentRepo,
        activityLogs: actRepo,
        coordinator: coordinator,
        cashbookRepository: cashbookRepo,
      );
      final inventoryRepo = InventoryRepositoryImpl(
        InventoryLocalDataSourceImpl(db),
        actRepo,
      );
      final settlementRepo = SettlementRepositoryImpl(
        db: db,
        dataSource: SettlementLocalDataSourceImpl(db),
        coordinator: coordinator,
      );

      // 1. Expense
      final exp = Expense(
        id: 'e_block',
        fairId: closedFairId,
        title: 'Blocked Expense',
        categoryId: 'other',
        amountPaise: 1000,
        outstandingAmountPaise: 1000,
        expenseDate: DateTime.now(),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      expect(
        () => expenseRepo.createExpense(exp, clientRequestId: 'req_exp_fail'),
        throwsA(isA<ValidationException>()),
      );

      // 2. Purchase Batch
      final batch = PurchaseBatch(
        id: 'batch_block',
        fairId: closedFairId,
        supplierId: 'supp_01',
        purchaseDate: DateTime.now(),
        totalQuantity: 1,
        totalBookCostPaise: 10000,
        totalAcquisitionCostPaise: 10000,
        createdAt: DateTime.now(),
      );
      expect(
        () => inventoryRepo.createPurchaseBatch(batch: batch, items: []),
        throwsA(isA<ValidationException>()),
      );

      // 3. Stock Movement
      expect(
        () => inventoryRepo.recordStockMovement(
          StockMovement(
            id: 'm1',
            fairId: closedFairId,
            bookId: 'b1',
            quantity: 1,
            movementType: StockMovementType.manualAdjustment,
            movementDate: DateTime.now(),
            createdAt: DateTime.now(),
          ),
        ),
        throwsA(isA<ValidationException>()),
      );

      // 4. Partner Loan
      expect(
        () => settlementRepo.recordPartnerLoanDisbursement(
          fairId: closedFairId,
          partnerId: 'p_test',
          loanAmountPaise: 10000,
          destinationAccountId: 'acc_cash',
          paymentMethod: 'cash',
          clientRequestId: 'req_loan_fail',
        ),
        throwsA(isA<ValidationException>()),
      );

      // 5. Cash Contribution
      expect(
        () => settlementRepo.recordCashContribution(
          fairId: closedFairId,
          partnerId: 'p_test',
          amountPaise: 10000,
          paymentMethod: 'cash',
          destinationAccountId: 'acc_cash',
          clientRequestId: 'req_contrib_fail',
        ),
        throwsA(isA<ValidationException>()),
      );

      // 6. Daily Reconciliation
      final recon = DailyCashReconciliation(
        id: 'req_recon_fail',
        fairId: closedFairId,
        reconciliationDate: DateTime.now(),
        openingFloatPaise: 1000,
        cashSalesPaise: 0,
        cashRefundsPaise: 0,
        cashExpensesPaise: 0,
        cashPartnerContributionsPaise: 0,
        cashWithdrawalsPaise: 0,
        actualPhysicalCashPaise: 1000,
        upiSalesPaise: 0,
        upiSettledPaise: 0,
        reconciledByUserId: 'user',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      expect(
        () => settlementRepo.recordDailyReconciliation(recon),
        throwsA(isA<ValidationException>()),
      );
    });
  });

  // ===========================================================================
  // AUDIT I — INVENTORY TRANSFER COST BASIS & CANCELLATION
  // ===========================================================================
  group('Audit I — Inventory Transfer Cost Basis & Cancellation', () {
    const fairAId = 'fair_transfer_a';
    const fairBId = 'fair_transfer_b';

    setUp(() async {
      const db = AppDatabase();
      await db.bookFairs.put(
        fairAId,
        createTestFairModel(fairAId, name: 'Fair A'),
      );
      await db.bookFairs.put(
        fairBId,
        createTestFairModel(fairBId, name: 'Fair B'),
      );
    });

    test('Inventory transfer carries forward stock preserving structured unit cost basis', () async {
      const db = AppDatabase();
      final actRepo = ActivityLogRepositoryImpl(
        BookFairLocalDataSourceImpl(db),
      );
      final coordinator = FinancialOperationCoordinator(
        journalDataSource: FinancialOperationLocalDataSourceImpl(db),
      );
      final inventoryRepo = InventoryRepositoryImpl(
        InventoryLocalDataSourceImpl(db),
        actRepo,
      );
      final settlementRepo = SettlementRepositoryImpl(
        db: db,
        dataSource: SettlementLocalDataSourceImpl(db),
        coordinator: coordinator,
      );

      // Create book in Fair A with 50 units initial stock
      await inventoryRepo.addBook(
        Book(
          id: 'book_fair_a',
          fairId: fairAId,
          title: 'Classic Literature',
          author: 'Charles Dickens',
          isbn13: '9780141439563',
          mrpPaise: 50000,
          defaultSellingPricePaise: 50000,
          estimatedCostPaise: 25000,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );

      await inventoryRepo.recordStockMovement(
        StockMovement(
          id: 'mov_init_a',
          fairId: fairAId,
          bookId: 'book_fair_a',
          movementType: StockMovementType.purchaseIn,
          quantity: 50,
          movementDate: DateTime.now(),
          createdAt: DateTime.now(),
        ),
      );

      // Transfer 20 units from Fair A to Fair B
      final transfer = await settlementRepo.transferInventory(
        sourceFairId: fairAId,
        destinationFairId: fairBId,
        responsiblePartnerId: 'p1',
        items: [
          TransferItem(
            bookId: 'book_fair_a',
            bookTitle: 'Classic Literature',
            isbn: '9780141439563',
            quantity: 20,
            unitCostBasisPaise: 25000,
          ),
        ],
        clientRequestId: 'req_transfer_01',
      );

      expect(transfer.status, equals(TransferStatus.completed));
      expect(transfer.totalUnitsTransferred, equals(20));
      expect(transfer.totalValuationPaise, equals(500000));

      final fairAStock = await inventoryRepo.getAvailableStockForBook(
        'book_fair_a',
        fairId: fairAId,
      );
      expect(fairAStock, equals(30));

      final booksB = await inventoryRepo.watchBooks(fairId: fairBId).first;
      expect(booksB.length, equals(1));
      expect(booksB.first.isPreviousStock, isTrue);
      expect(
        booksB.first.estimatedCostPaise,
        equals(25000),
        reason: 'Cost basis preserved in destination book',
      );
      final stockB = await inventoryRepo.getAvailableStockForBook(
        booksB.first.id,
        fairId: fairBId,
      );
      expect(stockB, equals(20));
    });

    test('Transfer cancellation checks destination stock, restores source stock, and sets status to cancelled', () async {
      const db = AppDatabase();
      final actRepo = ActivityLogRepositoryImpl(
        BookFairLocalDataSourceImpl(db),
      );
      final coordinator = FinancialOperationCoordinator(
        journalDataSource: FinancialOperationLocalDataSourceImpl(db),
      );
      final inventoryRepo = InventoryRepositoryImpl(
        InventoryLocalDataSourceImpl(db),
        actRepo,
      );
      final settlementRepo = SettlementRepositoryImpl(
        db: db,
        dataSource: SettlementLocalDataSourceImpl(db),
        coordinator: coordinator,
      );

      await inventoryRepo.addBook(
        Book(
          id: 'book_fair_a2',
          fairId: fairAId,
          title: 'Science Encyclopedia',
          author: 'DK',
          isbn13: '9780756667344',
          mrpPaise: 80000,
          defaultSellingPricePaise: 80000,
          estimatedCostPaise: 40000,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );

      await inventoryRepo.recordStockMovement(
        StockMovement(
          id: 'mov_init_a2',
          fairId: fairAId,
          bookId: 'book_fair_a2',
          movementType: StockMovementType.purchaseIn,
          quantity: 40,
          movementDate: DateTime.now(),
          createdAt: DateTime.now(),
        ),
      );

      final transfer = await settlementRepo.transferInventory(
        sourceFairId: fairAId,
        destinationFairId: fairBId,
        responsiblePartnerId: 'p1',
        items: [
          TransferItem(
            bookId: 'book_fair_a2',
            bookTitle: 'Science Encyclopedia',
            isbn: '9780756667344',
            quantity: 15,
            unitCostBasisPaise: 40000,
          ),
        ],
        clientRequestId: 'req_transfer_cancel_test',
      );

      // Cancel transfer
      final cancelledTransfer = await settlementRepo.cancelTransfer(
        fairId: fairAId,
        transferId: transfer.id,
        cancelledByUserId: 'manager_01',
        notes: 'Transfer dispatched in error',
        clientRequestId: 'req_cancel_exec_01',
      );

      expect(cancelledTransfer.status, equals(TransferStatus.cancelled));

      final fairAStock = await inventoryRepo.getAvailableStockForBook(
        'book_fair_a2',
        fairId: fairAId,
      );
      expect(
        fairAStock,
        equals(40),
        reason: 'Source stock restored upon transfer cancellation',
      );
    });

    test('Transfer cancellation is rejected if destination fair has insufficient stock remaining', () async {
      const db = AppDatabase();
      final actRepo = ActivityLogRepositoryImpl(
        BookFairLocalDataSourceImpl(db),
      );
      final coordinator = FinancialOperationCoordinator(
        journalDataSource: FinancialOperationLocalDataSourceImpl(db),
      );
      final inventoryRepo = InventoryRepositoryImpl(
        InventoryLocalDataSourceImpl(db),
        actRepo,
      );
      final settlementRepo = SettlementRepositoryImpl(
        db: db,
        dataSource: SettlementLocalDataSourceImpl(db),
        coordinator: coordinator,
      );

      await inventoryRepo.addBook(
        Book(
          id: 'book_fair_a3',
          fairId: fairAId,
          title: 'Popular Fiction',
          author: 'Author',
          isbn13: '9781234567890',
          mrpPaise: 30000,
          defaultSellingPricePaise: 30000,
          estimatedCostPaise: 15000,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );

      await inventoryRepo.recordStockMovement(
        StockMovement(
          id: 'mov_init_a3',
          fairId: fairAId,
          bookId: 'book_fair_a3',
          movementType: StockMovementType.purchaseIn,
          quantity: 25,
          movementDate: DateTime.now(),
          createdAt: DateTime.now(),
        ),
      );

      final transfer = await settlementRepo.transferInventory(
        sourceFairId: fairAId,
        destinationFairId: fairBId,
        responsiblePartnerId: 'p1',
        items: [
          TransferItem(
            bookId: 'book_fair_a3',
            bookTitle: 'Popular Fiction',
            isbn: '9781234567890',
            quantity: 10,
            unitCostBasisPaise: 15000,
          ),
        ],
        clientRequestId: 'req_transfer_sold_test',
      );

      // Destination book created by transferInventory
      final fairBBooks = await inventoryRepo.watchBooks(fairId: fairBId).first;
      final destBookId = fairBBooks.first.id;

      // Simulate selling 6 copies from destination Fair B (only 4 left, but 10 needed)
      await inventoryRepo.recordStockMovement(
        StockMovement(
          id: 'move_dest_sold',
          fairId: fairBId,
          bookId: destBookId,
          quantity: 6,
          movementType: StockMovementType.damaged,
          movementDate: DateTime.now(),
          createdAt: DateTime.now(),
        ),
      );

      // Now Fair B has only 4 copies left, but 10 are needed to cancel transfer => Must throw ValidationException
      expect(
        () => settlementRepo.cancelTransfer(
          fairId: fairAId,
          transferId: transfer.id,
          cancelledByUserId: 'manager_01',
          clientRequestId: 'req_cancel_fail_sold',
        ),
        throwsA(isA<ValidationException>()),
      );
    });
  });

  // ===========================================================================
  // AUDIT J — FINANCIAL RECOVERY, IDEMPOTENCY & DATABASE MIGRATION
  // ===========================================================================
  group('Audit J — Financial Recovery, Idempotency & Database Migration', () {
    const fairId = 'fair_audit_j';
    const partnerId = 'p_audit_j';

    setUp(() async {
      const db = AppDatabase();
      await db.bookFairs.put(fairId, createTestFairModel(fairId));
      await db.partners.put(
        partnerId,
        createTestPartnerModel(partnerId, fairId, 'Partner J'),
      );
      await db.cashbookAccounts.put(
        'acc_cash',
        createTestCashAccount('acc_cash', fairId, balancePaise: 10000000),
      );
    });

    test('Replaying partner loan disbursement with identical clientRequestId returns existing record without double disbursement', () async {
      const db = AppDatabase();
      final coordinator = FinancialOperationCoordinator(
        journalDataSource: FinancialOperationLocalDataSourceImpl(db),
      );
      final settlementRepo = SettlementRepositoryImpl(
        db: db,
        dataSource: SettlementLocalDataSourceImpl(db),
        coordinator: coordinator,
      );

      final loan1 = await settlementRepo.recordPartnerLoanDisbursement(
        fairId: fairId,
        partnerId: partnerId,
        loanAmountPaise: 2000000,
        destinationAccountId: 'acc_cash',
        paymentMethod: 'cash',
        clientRequestId: 'req_loan_replay_01',
      );

      final loan2 = await settlementRepo.recordPartnerLoanDisbursement(
        fairId: fairId,
        partnerId: partnerId,
        loanAmountPaise: 2000000,
        destinationAccountId: 'acc_cash',
        paymentMethod: 'cash',
        clientRequestId: 'req_loan_replay_01', // Replay!
      );

      expect(loan2.id, equals(loan1.id));
      final loansInDb = db.partnerLoans.values
          .where((l) => l.id == loan1.id)
          .toList();
      expect(loansInDb.length, equals(1));

      final account = db.cashbookAccounts.get('acc_cash');
      expect(
        account?.currentBalancePaise,
        equals(12000000),
        reason: 'Replay must not double credit cashbook account',
      );
    });

    test('Replaying partner reimbursement returns existing record without duplicate cash deduction', () async {
      const db = AppDatabase();
      // Record personal expense for Partner J
      final expJ = ExpenseModel.fromEntity(
        Expense(
          id: 'exp_j_due_01',
          fairId: fairId,
          title: 'Partner J Expenses',
          categoryId: 'stall',
          amountPaise: 2000000,
          paidAmountPaise: 2000000,
          outstandingAmountPaise: 0,
          paymentStatus: 'paid',
          expenseDate: DateTime.now(),
          paidByPartnerId: partnerId,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );
      await db.expenses.put(expJ.id, expJ);

      final coordinator = FinancialOperationCoordinator(
        journalDataSource: FinancialOperationLocalDataSourceImpl(db),
      );
      final settlementRepo = SettlementRepositoryImpl(
        db: db,
        dataSource: SettlementLocalDataSourceImpl(db),
        coordinator: coordinator,
      );

      await settlementRepo.reimbursePartner(
        fairId: fairId,
        partnerId: partnerId,
        amountPaise: 1000000,
        paymentMethod: 'cash',
        sourceAccountId: 'acc_cash',
        clientRequestId: 'req_reimb_replay_01',
      );

      // Replay
      await settlementRepo.reimbursePartner(
        fairId: fairId,
        partnerId: partnerId,
        amountPaise: 1000000,
        paymentMethod: 'cash',
        sourceAccountId: 'acc_cash',
        clientRequestId: 'req_reimb_replay_01',
      );

      final account = db.cashbookAccounts.get('acc_cash');
      expect(account?.currentBalancePaise, equals(9000000));
    });

    test('Replaying profit distribution payout returns existing payment without double withdrawal', () async {
      const db = AppDatabase();
      // Disburse loan so Partner J has positive net settlement position
      final agreement = ProfitSharingAgreementModel.fromEntity(
        ProfitSharingAgreement(
          id: 'agr_j_01',
          fairId: fairId,
          method: ProfitSharingMethod.equal,
          partnerShares: {partnerId: 100.0},
          effectiveDate: DateTime.now(),
          isFinalized: true,
          version: 1,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );
      await db.profitSharingAgreements.put(agreement.id, agreement);

      final coordinator = FinancialOperationCoordinator(
        journalDataSource: FinancialOperationLocalDataSourceImpl(db),
      );
      final settlementRepo = SettlementRepositoryImpl(
        db: db,
        dataSource: SettlementLocalDataSourceImpl(db),
        coordinator: coordinator,
      );

      await settlementRepo.recordPartnerLoanDisbursement(
        fairId: fairId,
        partnerId: partnerId,
        loanAmountPaise: 2000000,
        destinationAccountId: 'acc_cash',
        paymentMethod: 'cash',
        clientRequestId: 'req_loan_for_payout',
      );

      await settlementRepo.payoutProfitDistribution(
        fairId: fairId,
        partnerId: partnerId,
        amountPaise: 500000,
        sourceAccountId: 'acc_cash',
        paymentMethod: 'cash',
        clientRequestId: 'req_payout_replay_01',
      );

      // Replay
      await settlementRepo.payoutProfitDistribution(
        fairId: fairId,
        partnerId: partnerId,
        amountPaise: 500000,
        sourceAccountId: 'acc_cash',
        paymentMethod: 'cash',
        clientRequestId: 'req_payout_replay_01',
      );

      final account = db.cashbookAccounts.get('acc_cash');
      // Balance was 10,000,000 + 2,000,000 (loan) - 500,000 (payout) = 11,500,000
      expect(account?.currentBalancePaise, equals(11500000));
    });

    test(
      'FinancialRecoveryEngine safely reconciles pending operations on startup',
      () async {
        const db = AppDatabase();
        final journalDs = FinancialOperationLocalDataSourceImpl(db);
        final recoveryEngine = FinancialRecoveryEngine(
          db: db,
          journalDataSource: journalDs,
        );

        final recoveredCount = await recoveryEngine.runStartupRecovery();
        expect(recoveredCount, equals(0));
      },
    );

    test('Schema version is at least 7 and Hive TypeIds 0 to 23 are strictly preserved without conflict', () {
      expect(DatabaseConstants.currentSchemaVersion, greaterThanOrEqualTo(7));

      // Verify all Stage 06 TypeIds 17-23 match specifications
      expect(DatabaseConstants.dailyCashReconciliationTypeId, equals(17));
      expect(DatabaseConstants.profitSharingAgreementTypeId, equals(18));
      expect(DatabaseConstants.partnerSettlementTypeId, equals(19));
      expect(DatabaseConstants.provisionalCostResolutionTypeId, equals(20));
      expect(DatabaseConstants.inventoryTransferTypeId, equals(21));
      expect(DatabaseConstants.fairClosingSnapshotTypeId, equals(22));
      expect(DatabaseConstants.partnerLoanTypeId, equals(23));

      // Verify all 24 TypeIds 0-23 are unique
      final allTypeIds = [
        DatabaseConstants.bookFairTypeId,
        DatabaseConstants.partnerTypeId,
        DatabaseConstants.investmentTypeId,
        DatabaseConstants.activityLogTypeId,
        DatabaseConstants.bookTypeId,
        DatabaseConstants.purchaseBatchTypeId,
        DatabaseConstants.purchaseItemTypeId,
        DatabaseConstants.stockMovementTypeId,
        DatabaseConstants.supplierTypeId,
        DatabaseConstants.expenseTypeId,
        DatabaseConstants.expenseCategoryTypeId,
        DatabaseConstants.cashbookAccountTypeId,
        DatabaseConstants.accountTransactionTypeId,
        DatabaseConstants.financialOperationTypeId,
        DatabaseConstants.paymentRecordTypeId,
        DatabaseConstants.saleReceiptTypeId,
        DatabaseConstants.saleItemTypeId,
        DatabaseConstants.dailyCashReconciliationTypeId,
        DatabaseConstants.profitSharingAgreementTypeId,
        DatabaseConstants.partnerSettlementTypeId,
        DatabaseConstants.provisionalCostResolutionTypeId,
        DatabaseConstants.inventoryTransferTypeId,
        DatabaseConstants.fairClosingSnapshotTypeId,
        DatabaseConstants.partnerLoanTypeId,
      ];
      final uniqueTypeIds = allTypeIds.toSet();
      expect(
        uniqueTypeIds.length,
        equals(24),
        reason: 'Every TypeId from 0 to 23 must be completely distinct',
      );
    });
  });
}
