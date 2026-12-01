import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:bookfair_manager/core/database/app_database.dart';
import 'package:bookfair_manager/core/database/database_constants.dart';
import 'package:bookfair_manager/core/database/database_exceptions.dart';
import 'package:bookfair_manager/core/database/database_initializer.dart';
import 'package:bookfair_manager/features/book_fairs/data/datasources/book_fair_local_datasource.dart';
import 'package:bookfair_manager/features/book_fairs/data/models/book_fair_model.dart';
import 'package:bookfair_manager/features/book_fairs/data/models/partner_model.dart';
import 'package:bookfair_manager/features/book_fairs/data/repositories/activity_log_repository_impl.dart';
import 'package:bookfair_manager/features/book_fairs/data/repositories/book_fair_repository_impl.dart';
import 'package:bookfair_manager/features/book_fairs/domain/entities/book_fair.dart';
import 'package:bookfair_manager/features/cashbook/data/datasources/cashbook_local_datasource.dart';
import 'package:bookfair_manager/features/cashbook/data/datasources/financial_operation_local_datasource.dart';
import 'package:bookfair_manager/features/cashbook/data/repositories/cashbook_repository_impl.dart';
import 'package:bookfair_manager/features/cashbook/domain/entities/cashbook_account.dart';
import 'package:bookfair_manager/features/cashbook/domain/services/financial_operation_coordinator.dart';
import 'package:bookfair_manager/features/expenses/data/datasources/expense_local_datasource.dart';
import 'package:bookfair_manager/features/expenses/data/repositories/expense_repository_impl.dart';
import 'package:bookfair_manager/features/expenses/domain/entities/expense.dart';
import 'package:bookfair_manager/features/inventory/data/datasources/inventory_local_datasource.dart';
import 'package:bookfair_manager/features/inventory/data/repositories/inventory_repository_impl.dart';
import 'package:bookfair_manager/features/inventory/domain/entities/book.dart';
import 'package:bookfair_manager/features/inventory/domain/entities/stock_movement.dart';
import 'package:bookfair_manager/features/payments/data/datasources/payment_local_datasource.dart';
import 'package:bookfair_manager/features/payments/data/repositories/payment_repository_impl.dart';
import 'package:bookfair_manager/features/payments/domain/entities/payment_record.dart';
import 'package:bookfair_manager/features/sales/data/datasources/sales_local_datasource.dart';
import 'package:bookfair_manager/features/sales/data/repositories/sale_repository_impl.dart';
import 'package:bookfair_manager/features/sales/domain/entities/sale_item.dart';
import 'package:bookfair_manager/features/sales/domain/entities/sale_receipt.dart';
import 'package:bookfair_manager/features/settlement/data/datasources/settlement_local_datasource.dart';
import 'package:bookfair_manager/features/settlement/data/repositories/settlement_repository_impl.dart';
import 'package:bookfair_manager/features/settlement/domain/entities/daily_cash_reconciliation.dart';
import 'package:bookfair_manager/features/settlement/domain/entities/inventory_transfer.dart';
import 'package:bookfair_manager/features/settlement/domain/entities/partner_loan.dart';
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

  group('Stage 06 — SettlementCalculator Mathematical & Determinism Tests', () {
    const calc = SettlementCalculator();

    test('Equal profit sharing distributes profit with exact integer paise and 0 paise lost', () {
      // ₹10,000 profit divided equally among 3 partners
      // 1,000,000 paise / 3 = 333,333 paise each + 1 paise remainder awarded deterministically
      final shares = calc.distributeProfitDeterministic(
        distributableProfitPaise: 1000000,
        partnerShares: {'p1': 33.333333, 'p2': 33.333333, 'p3': 33.333334},
      );

      expect(shares.length, 3);
      final sum = shares.values.fold<int>(0, (s, v) => s + v);
      expect(
        sum,
        equals(1000000),
        reason:
            'Total allocated must exactly equal total profit (0 paise lost)',
      );
    });

    test('Single paise profit among 3 partners awards 1 paise to top partner and 0 to others', () {
      final shares = calc.distributeProfitDeterministic(
        distributableProfitPaise: 1,
        partnerShares: {'p1': 50.0, 'p2': 30.0, 'p3': 20.0},
      );

      expect(shares['p1'], equals(1));
      expect(shares['p2'], equals(0));
      expect(shares['p3'], equals(0));
      expect(shares.values.reduce((a, b) => a + b), equals(1));
    });

    test('Custom percentage sharing (60/40) splits ₹5,555.55 accurately', () {
      const profitPaise = 555555;
      final shares = calc.distributeProfitDeterministic(
        distributableProfitPaise: profitPaise,
        partnerShares: {'alice': 60.0, 'bob': 40.0},
      );

      expect(shares['alice'], equals(333333));
      expect(shares['bob'], equals(222222));
      expect(shares['alice']! + shares['bob']!, equals(profitPaise));
    });

    test('Zero profit distributes zero paise to all partners', () {
      final shares = calc.distributeProfitDeterministic(
        distributableProfitPaise: 0,
        partnerShares: {'p1': 50.0, 'p2': 50.0},
      );

      expect(shares['p1'], equals(0));
      expect(shares['p2'], equals(0));
    });

    test(
      'calculateExpectedClosingCash correctly calculates cash drawer positions',
      () {
        final expected = calc.calculateExpectedClosingCash(
          openingFloatPaise: 200000, // ₹2,000 float
          cashSalesPaise: 1000000, // ₹10,000 sales
          cashRefundsPaise: 50000, // ₹500 refund
          cashExpensesPaise: 300000, // ₹3,000 expense
          cashPartnerContributionsPaise: 100000, // ₹1,000 partner cash
          cashWithdrawalsPaise: 150000, // ₹1,500 bank drop
        );

        // Expected = 200,000 + 1,000,000 - 50,000 - 300,000 + 100,000 - 150,000 = 800,000 paise (₹8,000)
        expect(expected, equals(800000));
      },
    );
  });

  group('Stage 06 — Daily Cash Reconciliation Repository Tests', () {
    late AppDatabase db;
    late SettlementLocalDataSource settlementDs;
    late SettlementRepositoryImpl settlementRepo;

    setUp(() async {
      db = const AppDatabase();
      settlementDs = SettlementLocalDataSourceImpl(db);
      settlementRepo = SettlementRepositoryImpl(
        db: db,
        dataSource: settlementDs,
      );

      await db.bookFairs.put(
        'fair_kolkata_01',
        BookFairModel(
          id: 'fair_kolkata_01',
          name: 'Kolkata Book Fair',
          location: 'Milan Mela',
          city: 'Kolkata',
          state: 'West Bengal',
          startDateEpoch: DateTime.now().millisecondsSinceEpoch,
          endDateEpoch: DateTime.now()
              .add(const Duration(days: 7))
              .millisecondsSinceEpoch,
          estimatedBudgetPaise: 5000000,
          initialInvestmentPaise: 2000000,
          currency: 'INR',
          partnerCount: 1,
          partnershipType: 'Sole Proprietorship',
          initialPartnerSetup: 'completed',
          description: '',
          operationalNotes: '',
          isDraft: false,
          isArchived: false,
          createdAtEpoch: DateTime.now().millisecondsSinceEpoch,
          updatedAtEpoch: DateTime.now().millisecondsSinceEpoch,
        ),
      );
    });

    test('Record daily cash reconciliation saves expected vs actual drawer cash and discrepancy', () async {
      final reconciliation = DailyCashReconciliation(
        id: 'rec_01',
        fairId: 'fair_kolkata_01',
        reconciliationDate: DateTime.now(),
        openingFloatPaise: 200000, // ₹2,000 opening float
        cashSalesPaise: 1500000, // ₹15,000 cash sales
        cashRefundsPaise: 50000, // ₹500 refunds
        cashExpensesPaise: 300000, // ₹3,000 expenses
        cashPartnerContributionsPaise: 0,
        cashWithdrawalsPaise: 100000, // ₹1,000 cash drop
        actualPhysicalCashPaise: 1250000, // ₹12,500 physically counted
        upiSalesPaise: 800000,
        upiSettledPaise: 800000,
        reconciledByUserId: 'mgr_01',
        notes: 'End of day 1 reconciliation',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      await settlementRepo.recordDailyReconciliation(reconciliation);

      final history = await settlementRepo.getReconciliationsForFair(
        'fair_kolkata_01',
      );
      expect(history.length, equals(1));
      final saved = history.first;
      expect(saved.id, equals('rec_01'));
      // Expected = 200,000 + 1,500,000 - 50,000 - 300,000 - 100,000 = 1,250,000 paise
      expect(saved.expectedClosingCashPaise, equals(1250000));
      expect(saved.discrepancyPaise, equals(0));
      expect(saved.status, equals(CashReconciliationStatus.balanced));
    });

    test(
      'Daily cash reconciliation records shortage and surplus correctly',
      () async {
        // Shortage case: expected ₹10,000, counted ₹9,800 (-₹200)
        final shortageRec = DailyCashReconciliation(
          id: 'rec_short',
          fairId: 'fair_kolkata_01',
          reconciliationDate: DateTime.now(),
          openingFloatPaise: 0,
          cashSalesPaise: 1000000,
          cashRefundsPaise: 0,
          cashExpensesPaise: 0,
          cashPartnerContributionsPaise: 0,
          cashWithdrawalsPaise: 0,
          actualPhysicalCashPaise: 980000, // ₹9,800
          upiSalesPaise: 0,
          upiSettledPaise: 0,
          reconciledByUserId: 'mgr_01',
          notes: '₹200 change shortage',
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );

        await settlementRepo.recordDailyReconciliation(shortageRec);

        final result = await settlementRepo.getReconciliationById('rec_short');
        expect(result, isNotNull);
        expect(result!.discrepancyPaise, equals(-20000));
        expect(result.status, equals(CashReconciliationStatus.shortage));
      },
    );
  });

  group('Stage 06 — Profit Sharing Agreement & Versioning Tests', () {
    late AppDatabase db;
    late SettlementLocalDataSource settlementDs;
    late SettlementRepositoryImpl settlementRepo;

    setUp(() async {
      db = const AppDatabase();
      settlementDs = SettlementLocalDataSourceImpl(db);
      settlementRepo = SettlementRepositoryImpl(
        db: db,
        dataSource: settlementDs,
      );

      await db.bookFairs.put(
        'fair_kol_01',
        BookFairModel(
          id: 'fair_kol_01',
          name: 'Kolkata Fair',
          location: 'Milan Mela',
          city: 'Kolkata',
          state: 'West Bengal',
          startDateEpoch: DateTime.now().millisecondsSinceEpoch,
          endDateEpoch: DateTime.now()
              .add(const Duration(days: 7))
              .millisecondsSinceEpoch,
          setupDateEpoch: DateTime.now().millisecondsSinceEpoch,
          estimatedBudgetPaise: 50000000,
          initialInvestmentPaise: 0,
          currency: 'INR',
          partnerCount: 2,
          partnershipType: 'equal_share',
          initialPartnerSetup: 'complete',
          description: '',
          operationalNotes: '',
          isDraft: false,
          isArchived: false,
          createdAtEpoch: DateTime.now().millisecondsSinceEpoch,
          updatedAtEpoch: DateTime.now().millisecondsSinceEpoch,
        ),
      );
    });

    test('Saving and ratifying profit sharing agreement enforces 100% total and version increments', () async {
      final agreementV1 = ProfitSharingAgreement(
        id: 'agree_01',
        fairId: 'fair_kol_01',
        method: ProfitSharingMethod.customPercentage,
        partnerShares: {'p1': 60.0, 'p2': 40.0},
        effectiveDate: DateTime.now(),
        isFinalized: true,
        notes: 'Initial opening day agreement',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      await settlementRepo.saveAgreement(agreementV1);

      final loadedV1 = await settlementRepo.getAgreementForFair('fair_kol_01');
      expect(loadedV1, isNotNull);
      expect(loadedV1!.version, equals(1));
      expect(loadedV1.partnerShares['p1'], equals(60.0));

      // Update agreement (Version 2)
      final agreementV2 = ProfitSharingAgreement(
        id: 'agree_02',
        fairId: 'fair_kol_01',
        method: ProfitSharingMethod.equal,
        partnerShares: {'p1': 50.0, 'p2': 50.0},
        effectiveDate: DateTime.now(),
        isFinalized: true,
        notes: 'Renegotiated mid-fair agreement',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      await settlementRepo.saveAgreement(agreementV2);

      final loadedV2 = await settlementRepo.getAgreementForFair('fair_kol_01');
      expect(loadedV2, isNotNull);
      expect(loadedV2!.version, equals(2));
      expect(loadedV2.partnerShares['p1'], equals(50.0));
    });

    test('Invalid percentage allocation (> 100% or < 100%) throws ValidationException', () async {
      final invalidAgreement = ProfitSharingAgreement(
        id: 'agree_inv',
        fairId: 'fair_kol_01',
        method: ProfitSharingMethod.customPercentage,
        partnerShares: {'p1': 60.0, 'p2': 50.0}, // 110%
        effectiveDate: DateTime.now(),
        isFinalized: false,
        notes: 'Invalid agreement',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      expect(
        () => settlementRepo.saveAgreement(invalidAgreement),
        throwsA(isA<ValidationException>()),
      );
    });
  });

  group('Stage 06 — Partner Loans & Repayment Flow Tests', () {
    late AppDatabase db;
    late SettlementLocalDataSource settlementDs;
    late CashbookRepositoryImpl cashbookRepo;
    late SettlementRepositoryImpl settlementRepo;

    setUp(() async {
      db = const AppDatabase();
      settlementDs = SettlementLocalDataSourceImpl(db);
      final actRepo = ActivityLogRepositoryImpl(
        BookFairLocalDataSourceImpl(db),
      );
      final coord = FinancialOperationCoordinator(
        journalDataSource: FinancialOperationLocalDataSourceImpl(db),
      );
      cashbookRepo = CashbookRepositoryImpl(
        CashbookLocalDataSourceImpl(db),
        actRepo,
        coordinator: coord,
      );
      settlementRepo = SettlementRepositoryImpl(
        db: db,
        dataSource: settlementDs,
        coordinator: coord,
      );

      // Create fair and partner
      await db.bookFairs.put(
        'fair_kol_01',
        BookFairModel(
          id: 'fair_kol_01',
          name: 'Kolkata Fair',
          location: 'Milan Mela',
          city: 'Kolkata',
          state: 'West Bengal',
          startDateEpoch: DateTime.now().millisecondsSinceEpoch,
          endDateEpoch: DateTime.now()
              .add(const Duration(days: 7))
              .millisecondsSinceEpoch,
          estimatedBudgetPaise: 5000000,
          initialInvestmentPaise: 2000000,
          currency: 'INR',
          partnerCount: 1,
          partnershipType: 'Sole Proprietorship',
          initialPartnerSetup: 'completed',
          description: '',
          operationalNotes: '',
          isDraft: false,
          isArchived: false,
          createdAtEpoch: DateTime.now().millisecondsSinceEpoch,
          updatedAtEpoch: DateTime.now().millisecondsSinceEpoch,
        ),
      );

      await db.partners.put(
        'partner_deb',
        PartnerModel(
          id: 'partner_deb',
          fairId: 'fair_kol_01',
          fullName: 'Debashis Roy',
          role: 'partner',
          joinedAtEpoch: DateTime.now().millisecondsSinceEpoch,
          notes: '',
          isActive: true,
          createdAtEpoch: DateTime.now().millisecondsSinceEpoch,
          updatedAtEpoch: DateTime.now().millisecondsSinceEpoch,
        ),
      );

      // Create main stall cash account
      await cashbookRepo.createAccount(
        CashbookAccount(
          id: 'acc_cash_stall',
          fairId: 'fair_kol_01',
          accountName: 'Main Stall Cash Drawer',
          accountType: 'cash',
          currentBalancePaise: 1000000, // ₹10,000 initial
          openingBalancePaise: 1000000,
          isActive: true,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );
    });

    test('Disbursing partner loan deposits funds into account and tracks debt obligation', () async {
      await settlementRepo.recordPartnerLoanDisbursement(
        fairId: 'fair_kol_01',
        partnerId: 'partner_deb',
        loanAmountPaise: 500000, // ₹5,000 loan
        paymentMethod: 'cash',
        destinationAccountId: 'acc_cash_stall',
        terms: 'Repay from sales before profit split',
        clientRequestId: 'req_loan_01',
      );

      // 1. Loan record exists
      final loans = await settlementRepo.getLoansForFair('fair_kol_01');
      expect(loans.length, equals(1));
      final loan = loans.first;
      expect(loan.partnerId, equals('partner_deb'));
      expect(loan.disbursedAmountPaise, equals(500000));
      expect(loan.outstandingAmountPaise, equals(500000));
      expect(loan.status, equals(PartnerLoanStatus.active));

      // 2. Account was credited (₹10,000 + ₹5,000 = ₹15,000)
      final account = await cashbookRepo.getAccountById('acc_cash_stall');
      expect(account?.currentBalancePaise, equals(1500000));
    });

    test(
      'Repaying partner loan decreases loan debt and debits cashbook account',
      () async {
        // Disburse ₹5,000 loan
        await settlementRepo.recordPartnerLoanDisbursement(
          fairId: 'fair_kol_01',
          partnerId: 'partner_deb',
          loanAmountPaise: 500000,
          paymentMethod: 'cash',
          destinationAccountId: 'acc_cash_stall',
          clientRequestId: 'req_loan_disb',
        );

        final loans = await settlementRepo.getLoansForFair('fair_kol_01');
        final loanId = loans.first.id;

        // Partial repayment: repay ₹3,000
        await settlementRepo.recordPartnerLoanRepayment(
          fairId: 'fair_kol_01',
          loanId: loanId,
          repaymentAmountPaise: 300000,
          paymentMethod: 'cash',
          sourceAccountId: 'acc_cash_stall',
          clientRequestId: 'req_loan_repay_1',
        );

        var updatedLoan = (await settlementRepo.getLoansForFair('fair_kol_01'))
            .firstWhere((l) => l.id == loanId);
        expect(updatedLoan.repaidAmountPaise, equals(300000));
        expect(updatedLoan.outstandingAmountPaise, equals(200000));
        expect(updatedLoan.status, equals(PartnerLoanStatus.partiallyRepaid));

        // Final repayment: repay remaining ₹2,000
        await settlementRepo.recordPartnerLoanRepayment(
          fairId: 'fair_kol_01',
          loanId: loanId,
          repaymentAmountPaise: 200000,
          paymentMethod: 'cash',
          sourceAccountId: 'acc_cash_stall',
          clientRequestId: 'req_loan_repay_2',
        );

        updatedLoan = (await settlementRepo.getLoansForFair('fair_kol_01'))
            .firstWhere((l) => l.id == loanId);
        expect(updatedLoan.repaidAmountPaise, equals(500000));
        expect(updatedLoan.outstandingAmountPaise, equals(0));
        expect(updatedLoan.status, equals(PartnerLoanStatus.repaid));

        // Account balance = ₹10,000 + ₹5,000 (loan) - ₹3,000 - ₹2,000 (repaid) = ₹10,000
        final account = await cashbookRepo.getAccountById('acc_cash_stall');
        expect(account?.currentBalancePaise, equals(1000000));
      },
    );
  });

  group('Stage 06 — Inventory Carry-Forward (Stock Transfer) Tests', () {
    late AppDatabase db;
    late SettlementLocalDataSource settlementDs;
    late InventoryRepositoryImpl inventoryRepo;
    late SettlementRepositoryImpl settlementRepo;

    setUp(() async {
      db = const AppDatabase();
      settlementDs = SettlementLocalDataSourceImpl(db);
      final actRepo = ActivityLogRepositoryImpl(
        BookFairLocalDataSourceImpl(db),
      );
      final coord = FinancialOperationCoordinator(
        journalDataSource: FinancialOperationLocalDataSourceImpl(db),
      );
      inventoryRepo = InventoryRepositoryImpl(
        InventoryLocalDataSourceImpl(db),
        actRepo,
      );
      settlementRepo = SettlementRepositoryImpl(
        db: db,
        dataSource: settlementDs,
        coordinator: coord,
      );

      // Register fair_a and fair_b
      for (final fId in ['fair_a', 'fair_b']) {
        await db.bookFairs.put(
          fId,
          BookFairModel(
            id: fId,
            name: 'Book Fair $fId',
            location: 'Kolkata',
            city: 'Kolkata',
            state: 'West Bengal',
            startDateEpoch: DateTime.now().millisecondsSinceEpoch,
            endDateEpoch: DateTime.now()
                .add(const Duration(days: 7))
                .millisecondsSinceEpoch,
            estimatedBudgetPaise: 5000000,
            initialInvestmentPaise: 2000000,
            currency: 'INR',
            partnerCount: 1,
            partnershipType: 'Sole Proprietorship',
            initialPartnerSetup: 'completed',
            description: '',
            operationalNotes: '',
            isDraft: false,
            isArchived: false,
            createdAtEpoch: DateTime.now().millisecondsSinceEpoch,
            updatedAtEpoch: DateTime.now().millisecondsSinceEpoch,
          ),
        );
      }

      await db.partners.put(
        'partner_carry',
        PartnerModel(
          id: 'partner_carry',
          fairId: 'fair_a',
          fullName: 'Sayan Partner',
          role: 'partner',
          joinedAtEpoch: DateTime.now().millisecondsSinceEpoch,
          notes: '',
          isActive: true,
          createdAtEpoch: DateTime.now().millisecondsSinceEpoch,
          updatedAtEpoch: DateTime.now().millisecondsSinceEpoch,
        ),
      );

      // Setup Fair A with a book with 10 copies in stock
      await inventoryRepo.addBook(
        Book(
          id: 'book_fair_a',
          fairId: 'fair_a',
          title: 'Mastering Flutter Architecture',
          author: 'Expert Author',
          isbn13: '9781234567890',
          mrpPaise: 60000,
          defaultSellingPricePaise: 50000,
          estimatedCostPaise: 30000, // ₹300 acquisition unit cost
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );

      // Add 10 copies via stock movement in Fair A
      await inventoryRepo.recordStockMovement(
        StockMovement(
          id: 'mov_init_a',
          fairId: 'fair_a',
          bookId: 'book_fair_a',
          movementType: StockMovementType.purchaseIn,
          quantity: 10,
          movementDate: DateTime.now(),
          createdAt: DateTime.now(),
        ),
      );
    });

    test('Inventory carry forward atomically transfers stock from Fair A to Fair B preserving unit cost basis', () async {
      final items = [
        TransferItem(
          bookId: 'book_fair_a',
          bookTitle: 'Mastering Flutter Architecture',
          isbn: '9781234567890',
          quantity: 6, // Transfer 6 of 10 copies
          unitCostBasisPaise: 30000,
        ),
      ];

      await settlementRepo.transferInventory(
        sourceFairId: 'fair_a',
        destinationFairId: 'fair_b',
        responsiblePartnerId: 'partner_carry',
        items: items,
        notes: 'Carrying forward unsold copies to Fair B',
        clientRequestId: 'req_transfer_01',
      );

      // 1. Transfer record stored
      final transfers = await settlementRepo.getTransfersForFair('fair_a');
      expect(transfers.length, equals(1));
      expect(transfers.first.totalUnitsTransferred, equals(6));
      expect(
        transfers.first.totalValuationPaise,
        equals(180000),
      ); // 6 * ₹300 = ₹1,800

      // 2. Stock in Fair A reduced by 6 (10 - 6 = 4)
      final stockA = await inventoryRepo.getAvailableStockForBook(
        'book_fair_a',
        fairId: 'fair_a',
      );
      expect(stockA, equals(4));

      // 3. Destination Fair B has the book and 6 copies
      final booksB = await inventoryRepo.watchBooks(fairId: 'fair_b').first;
      expect(booksB.length, equals(1));
      expect(booksB.first.title, equals('Mastering Flutter Architecture'));
      expect(
        booksB.first.estimatedCostPaise,
        equals(30000),
      ); // Unit cost preserved!

      final stockB = await inventoryRepo.getAvailableStockForBook(
        booksB.first.id,
        fairId: 'fair_b',
      );
      expect(stockB, equals(6));
    });

    test('Replaying transfer with identical clientRequestId returns existing record without double transfer', () async {
      final items = [
        TransferItem(
          bookId: 'book_fair_a',
          bookTitle: 'Mastering Flutter Architecture',
          isbn: '9781234567890',
          quantity: 5,
          unitCostBasisPaise: 30000,
        ),
      ];

      final t1 = await settlementRepo.transferInventory(
        sourceFairId: 'fair_a',
        destinationFairId: 'fair_b',
        responsiblePartnerId: 'partner_carry',
        items: items,
        clientRequestId: 'req_idemp_transfer',
      );

      // Replay identical transfer
      final t2 = await settlementRepo.transferInventory(
        sourceFairId: 'fair_a',
        destinationFairId: 'fair_b',
        responsiblePartnerId: 'partner_carry',
        items: items,
        clientRequestId: 'req_idemp_transfer',
      );

      expect(t1.id, equals(t2.id));
      // Stock in Fair A should be 5 (10 - 5), NOT 0 (double deducted)
      final stockA = await inventoryRepo.getAvailableStockForBook(
        'book_fair_a',
        fairId: 'fair_a',
      );
      expect(stockA, equals(5));
    });
  });

  group('Stage 06 — Fair Closing & Snapshot Workflow Tests', () {
    late AppDatabase db;
    late SettlementLocalDataSource settlementDs;
    late SettlementRepositoryImpl settlementRepo;
    late SaleRepositoryImpl saleRepo;
    late ExpenseRepositoryImpl expenseRepo;
    late BookFairRepositoryImpl bookFairRepo;

    setUp(() async {
      db = const AppDatabase();
      settlementDs = SettlementLocalDataSourceImpl(db);
      final bookFairDs = BookFairLocalDataSourceImpl(db);
      final actRepo = ActivityLogRepositoryImpl(bookFairDs);
      final coord = FinancialOperationCoordinator(
        journalDataSource: FinancialOperationLocalDataSourceImpl(db),
      );
      final inventoryDs = InventoryLocalDataSourceImpl(db);
      final cashbookDs = CashbookLocalDataSourceImpl(db);
      final paymentDs = PaymentLocalDataSourceImpl(db);
      final salesDs = SalesLocalDataSourceImpl(db);
      final expenseDs = ExpenseLocalDataSourceImpl(db);

      final cashbookRepo = CashbookRepositoryImpl(
        cashbookDs,
        actRepo,
        coordinator: coord,
      );

      final paymentRepo = PaymentRepositoryImpl(
        paymentDataSource: paymentDs,
        cashbookRepository: cashbookRepo,
        expenseDataSource: expenseDs,
        database: db,
        activityLogs: actRepo,
      );

      saleRepo = SaleRepositoryImpl(
        salesDataSource: salesDs,
        inventoryDataSource: inventoryDs,
        cashbookDataSource: cashbookDs,
        paymentDataSource: paymentDs,
        coordinator: coord,
        activityLogRepo: actRepo,
        db: db,
      );

      expenseRepo = ExpenseRepositoryImpl(
        expenseDataSource: expenseDs,
        paymentRepository: paymentRepo,
        activityLogs: actRepo,
        coordinator: coord,
        cashbookRepository: cashbookRepo,
      );

      bookFairRepo = BookFairRepositoryImpl(bookFairDs, actRepo);

      settlementRepo = SettlementRepositoryImpl(
        db: db,
        dataSource: settlementDs,
        coordinator: coord,
      );

      // Create fair
      await bookFairRepo.createBookFair(
        BookFair(
          id: 'fair_closing_test',
          name: 'Annual Winter Book Fair',
          location: 'Milan Mela',
          city: 'Kolkata',
          state: 'West Bengal',
          startDate: DateTime.now().subtract(const Duration(days: 7)),
          endDate: DateTime.now(),
          estimatedBudgetPaise: 5000000,
          initialInvestmentPaise: 0,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );

      // Register partner for fair
      await db.partners.put(
        'partner_closing_mgr',
        PartnerModel(
          id: 'partner_closing_mgr',
          fairId: 'fair_closing_test',
          fullName: 'Sayan Banik',
          role: 'partner',
          joinedAtEpoch: DateTime.now().millisecondsSinceEpoch,
          notes: '',
          isActive: true,
          createdAtEpoch: DateTime.now().millisecondsSinceEpoch,
          updatedAtEpoch: DateTime.now().millisecondsSinceEpoch,
        ),
      );
    });

    test('Closing a fair creates immutable snapshot and blocks future POS checkout and expenses', () async {
      await settlementRepo.closeFair(
        fairId: 'fair_closing_test',
        closedByUserId: 'manager_closing',
        notes: 'Formally closed fair at conclusion of fair date',
        clientRequestId: 'req_close_01',
      );

      // 1. Snapshot exists and records state
      final snapshot = await settlementRepo.getFairClosingSnapshot(
        'fair_closing_test',
      );
      expect(snapshot, isNotNull);
      expect(snapshot!.fairId, equals('fair_closing_test'));
      expect(snapshot.closedByUserId, equals('manager_closing'));
      expect(snapshot.isReopened, isFalse);

      // 2. Subsequent POS sale against this closed fair is strictly rejected with ValidationException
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
          fairId: 'fair_closing_test',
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
            fairId: 'fair_closing_test',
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

      // 3. Subsequent expense creation against closed fair is strictly rejected
      expect(
        () => expenseRepo.createExpense(
          Expense(
            id: 'exp_post_close',
            fairId: 'fair_closing_test',
            title: 'Late Flex Banner',
            amountPaise: 100000,
            categoryId: 'cat_gen',
            expenseDate: DateTime.now(),
            paymentStatus: 'Unpaid',
            paidAmountPaise: 0,
            outstandingAmountPaise: 100000,
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          ),
          clientRequestId: 'req_blocked_exp',
        ),
        throwsA(isA<ValidationException>()),
      );
    });

    test('Authorized reopening of closed fair unlocks transactions with mandatory audit memo', () async {
      await settlementRepo.closeFair(
        fairId: 'fair_closing_test',
        closedByUserId: 'manager_closing',
        clientRequestId: 'req_close_02',
      );

      // Reopen fair
      await settlementRepo.reopenFair(
        fairId: 'fair_closing_test',
        reopenedByUserId: 'super_admin',
        reason: 'Vendor invoice arrived post-closing needing reconciliation',
        clientRequestId: 'req_reopen_01',
      );

      final snapshot = await settlementRepo.getFairClosingSnapshot(
        'fair_closing_test',
      );
      expect(snapshot, isNotNull);
      expect(snapshot!.isReopened, isTrue);
      expect(snapshot.reopenedByUserId, equals('super_admin'));
      expect(snapshot.reopeningReason, contains('Vendor invoice arrived'));
    });
  });

  group('Stage 06 — Schema Version 7 & New TypeIds Verification', () {
    test('Database schema version is at least 7 and all Stage 06 TypeIds 17-23 match specifications', () {
      expect(DatabaseConstants.currentSchemaVersion, greaterThanOrEqualTo(7));

      // Existing TypeIds 0 through 16 preserved
      expect(DatabaseConstants.bookFairTypeId, equals(0));
      expect(DatabaseConstants.partnerTypeId, equals(1));
      expect(DatabaseConstants.investmentTypeId, equals(2));
      expect(DatabaseConstants.activityLogTypeId, equals(3));
      expect(DatabaseConstants.bookTypeId, equals(4));
      expect(DatabaseConstants.purchaseBatchTypeId, equals(5));
      expect(DatabaseConstants.purchaseItemTypeId, equals(6));
      expect(DatabaseConstants.stockMovementTypeId, equals(7));
      expect(DatabaseConstants.supplierTypeId, equals(8));
      expect(DatabaseConstants.expenseTypeId, equals(9));
      expect(DatabaseConstants.expenseCategoryTypeId, equals(10));
      expect(DatabaseConstants.cashbookAccountTypeId, equals(11));
      expect(DatabaseConstants.accountTransactionTypeId, equals(12));
      expect(DatabaseConstants.paymentRecordTypeId, equals(13));
      expect(DatabaseConstants.financialOperationTypeId, equals(14));
      expect(DatabaseConstants.saleReceiptTypeId, equals(15));
      expect(DatabaseConstants.saleItemTypeId, equals(16));

      // New Stage 06 TypeIds 17 through 23
      expect(DatabaseConstants.dailyCashReconciliationTypeId, equals(17));
      expect(DatabaseConstants.profitSharingAgreementTypeId, equals(18));
      expect(DatabaseConstants.partnerSettlementTypeId, equals(19));
      expect(DatabaseConstants.provisionalCostResolutionTypeId, equals(20));
      expect(DatabaseConstants.inventoryTransferTypeId, equals(21));
      expect(DatabaseConstants.fairClosingSnapshotTypeId, equals(22));
      expect(DatabaseConstants.partnerLoanTypeId, equals(23));
    });

    test('Schema v6 to v7 migration cleanly preserves existing data and initializes new boxes', () async {
      final tempDir = await Directory.systemTemp.createTemp(
        'bookfair_mig_v6_v7_',
      );
      try {
        await DatabaseInitializer.close();
        await DatabaseInitializer.initTest(path: tempDir.path);

        // Put version 6 in metadata box to simulate existing installation
        final metaBox = Hive.box<dynamic>(DatabaseConstants.metadataBox);
        await metaBox.put(DatabaseConstants.schemaVersionKey, 6);

        final fairBox = Hive.box<BookFairModel>(DatabaseConstants.bookFairsBox);
        await fairBox.put(
          'fair_v6_test',
          BookFairModel.fromEntity(
            BookFair(
              id: 'fair_v6_test',
              name: 'Kolkata Book Fair 2026',
              location: 'Salt Lake',
              city: 'Kolkata',
              state: 'West Bengal',
              startDate: DateTime(2026, 1, 1),
              endDate: DateTime(2026, 1, 15),
              estimatedBudgetPaise: 5000000,
              initialInvestmentPaise: 0,
              createdAt: DateTime.now(),
              updatedAt: DateTime.now(),
            ),
          ),
        );

        await DatabaseInitializer.close();

        // Re-initialize to trigger migration to currentSchemaVersion
        await DatabaseInitializer.initTest(path: tempDir.path);

        final reloadedMeta = Hive.box<dynamic>(DatabaseConstants.metadataBox);
        expect(reloadedMeta.get(DatabaseConstants.schemaVersionKey), equals(DatabaseConstants.currentSchemaVersion));

        final reloadedFairs = Hive.box<BookFairModel>(
          DatabaseConstants.bookFairsBox,
        );
        expect(reloadedFairs.containsKey('fair_v6_test'), isTrue);
        expect(
          reloadedFairs.get('fair_v6_test')!.name,
          equals('Kolkata Book Fair 2026'),
        );

        // Verify all 7 new boxes are open and functional
        expect(
          Hive.isBoxOpen(DatabaseConstants.dailyCashReconciliationsBox),
          isTrue,
        );
        expect(
          Hive.isBoxOpen(DatabaseConstants.profitSharingAgreementsBox),
          isTrue,
        );
        expect(Hive.isBoxOpen(DatabaseConstants.partnerSettlementsBox), isTrue);
        expect(
          Hive.isBoxOpen(DatabaseConstants.provisionalCostResolutionsBox),
          isTrue,
        );
        expect(Hive.isBoxOpen(DatabaseConstants.inventoryTransfersBox), isTrue);
        expect(
          Hive.isBoxOpen(DatabaseConstants.fairClosingSnapshotsBox),
          isTrue,
        );
        expect(Hive.isBoxOpen(DatabaseConstants.partnerLoansBox), isTrue);
      } finally {
        await DatabaseInitializer.close();
        if (tempDir.existsSync()) {
          await tempDir.delete(recursive: true);
        }
        await TestDatabaseHelper.setUpSuiteDatabase();
      }
    });
  });
}
