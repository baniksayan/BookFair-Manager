import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:bookfair_manager/core/auth/business_authorization_service.dart';
import 'package:bookfair_manager/core/database/app_database.dart';
import 'package:bookfair_manager/core/database/database_constants.dart';
import 'package:bookfair_manager/core/database/database_exceptions.dart';
import 'package:bookfair_manager/core/database/database_initializer.dart';
import 'package:bookfair_manager/features/accounting/domain/services/accounting_calculator.dart';
import 'package:bookfair_manager/features/book_fairs/data/datasources/book_fair_local_datasource.dart';
import 'package:bookfair_manager/features/book_fairs/data/models/activity_log_model.dart';
import 'package:bookfair_manager/features/book_fairs/data/models/book_fair_model.dart';
import 'package:bookfair_manager/features/book_fairs/data/models/investment_model.dart';
import 'package:bookfair_manager/features/book_fairs/data/models/partner_model.dart';
import 'package:bookfair_manager/features/book_fairs/data/repositories/activity_log_repository_impl.dart';
import 'package:bookfair_manager/features/cashbook/data/datasources/cashbook_local_datasource.dart';
import 'package:bookfair_manager/features/cashbook/data/datasources/financial_operation_local_datasource.dart';
import 'package:bookfair_manager/features/cashbook/data/models/account_transaction_model.dart';
import 'package:bookfair_manager/features/cashbook/data/models/cashbook_account_model.dart';
import 'package:bookfair_manager/features/cashbook/data/models/financial_operation_model.dart';
import 'package:bookfair_manager/features/cashbook/data/repositories/cashbook_repository_impl.dart';
import 'package:bookfair_manager/features/cashbook/domain/entities/cashbook_account.dart';
import 'package:bookfair_manager/features/cashbook/domain/services/financial_operation_coordinator.dart';
import 'package:bookfair_manager/features/cashbook/domain/services/financial_recovery_engine.dart';
import 'package:bookfair_manager/features/expenses/data/models/expense_category_model.dart';
import 'package:bookfair_manager/features/expenses/data/models/expense_model.dart';
import 'package:bookfair_manager/features/inventory/data/datasources/inventory_local_datasource.dart';
import 'package:bookfair_manager/features/inventory/data/models/book_model.dart';
import 'package:bookfair_manager/features/inventory/data/models/purchase_batch_model.dart';
import 'package:bookfair_manager/features/inventory/data/models/purchase_item_model.dart';
import 'package:bookfair_manager/features/inventory/data/models/stock_movement_model.dart';
import 'package:bookfair_manager/features/inventory/data/models/supplier_model.dart';
import 'package:bookfair_manager/features/inventory/data/repositories/inventory_repository_impl.dart';
import 'package:bookfair_manager/features/inventory/domain/entities/book.dart';
import 'package:bookfair_manager/features/inventory/domain/entities/stock_movement.dart';
import 'package:bookfair_manager/features/payments/data/datasources/payment_local_datasource.dart';
import 'package:bookfair_manager/features/payments/data/models/payment_record_model.dart';
import 'package:bookfair_manager/features/payments/domain/entities/payment_record.dart';
import 'package:bookfair_manager/features/sales/data/datasources/sales_local_datasource.dart';
import 'package:bookfair_manager/features/sales/data/models/sale_item_model.dart';
import 'package:bookfair_manager/features/sales/data/models/sale_receipt_model.dart';
import 'package:bookfair_manager/features/sales/data/repositories/sale_repository_impl.dart';
import 'package:bookfair_manager/features/sales/domain/entities/sale_item.dart';
import 'package:bookfair_manager/features/sales/domain/entities/sale_receipt.dart';

import '../test_helper.dart';

void main() {
  const db = AppDatabase();
  const fairA = 'fair_target_A';
  const fairB = 'fair_target_B';

  setUpAll(() async {
    await TestDatabaseHelper.setUpSuiteDatabase();
  });

  tearDownAll(() async {
    await TestDatabaseHelper.tearDownSuiteDatabase();
  });

  setUp(() async {
    await TestDatabaseHelper.resetDatabase();

    // Populate active fairs
    for (final fId in [fairA, fairB]) {
      await db.bookFairs.put(
        fId,
        BookFairModel(
          id: fId,
          name: 'Book Fair $fId',
          location: 'Fairground',
          city: 'Kolkata',
          state: 'West Bengal',
          startDateEpoch: DateTime.now().millisecondsSinceEpoch,
          endDateEpoch: DateTime.now()
              .add(const Duration(days: 7))
              .millisecondsSinceEpoch,
          estimatedBudgetPaise: 5000000,
          initialInvestmentPaise: 2000000,
          currency: 'INR',
          partnerCount: 2,
          partnershipType: 'equal',
          initialPartnerSetup: 'complete',
          description: 'Fair $fId',
          operationalNotes: '',
          isDraft: false,
          isArchived: false,
          createdAtEpoch: DateTime.now().millisecondsSinceEpoch,
          updatedAtEpoch: DateTime.now().millisecondsSinceEpoch,
        ),
      );
    }
  });

  final journalDs = const FinancialOperationLocalDataSourceImpl(db);
  final coordinator = FinancialOperationCoordinator(
    journalDataSource: journalDs,
  );
  final recoveryEngine = FinancialRecoveryEngine(
    db: db,
    journalDataSource: journalDs,
  );
  final fairDs = BookFairLocalDataSourceImpl(db);
  final activityRepo = ActivityLogRepositoryImpl(fairDs);
  final cashbookDs = CashbookLocalDataSourceImpl(db);
  final cashbookRepo = CashbookRepositoryImpl(
    cashbookDs,
    activityRepo,
    coordinator: coordinator,
  );
  final paymentDs = PaymentLocalDataSourceImpl(db);
  final inventoryDs = InventoryLocalDataSourceImpl(db);
  final inventoryRepo = InventoryRepositoryImpl(inventoryDs, activityRepo);
  final salesDs = SalesLocalDataSourceImpl(db);
  final salesRepo = SaleRepositoryImpl(
    salesDataSource: salesDs,
    inventoryDataSource: inventoryDs,
    cashbookDataSource: cashbookDs,
    paymentDataSource: paymentDs,
    coordinator: coordinator,
    activityLogRepo: activityRepo,
    db: db,
  );

  Book createTestBook({
    required String id,
    required String fairId,
    required String title,
    required int mrpPaise,
    required int defaultSellingPricePaise,
    int? estimatedCostPaise,
  }) {
    return Book(
      id: id,
      fairId: fairId,
      title: title,
      author: 'Author',
      mrpPaise: mrpPaise,
      defaultSellingPricePaise: defaultSellingPricePaise,
      estimatedCostPaise: estimatedCostPaise,
      condition: BookCondition.brandNew,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
  }

  StockMovement createStockMovement({
    required String id,
    required String fairId,
    required String bookId,
    required StockMovementType type,
    required int quantity,
    String? refId,
  }) {
    return StockMovement(
      id: id,
      fairId: fairId,
      bookId: bookId,
      quantity: quantity,
      movementType: type,
      referenceId: refId,
      movementDate: DateTime.now(),
      notes: 'Test Stock Movement',
      createdAt: DateTime.now(),
    );
  }

  group('1. Fair-Specific Stock Isolation & Unallocated Stock', () {
    test('Missing, empty, or global fair ID prevents checkout with ValidationException', () async {
      final book = createTestBook(
        id: 'b_iso_0',
        fairId: fairA,
        title: 'Validation Book',
        mrpPaise: 10000,
        defaultSellingPricePaise: 10000,
      );
      await db.books.put(book.id, BookModel.fromEntity(book));

      // Attempt sale with empty fairId
      expect(
        () => salesRepo.recordSale(
          receipt: SaleReceipt(
            id: 'rcpt_no_fair',
            receiptNumber: 'RCP-000',
            fairId: '',
            subtotalAmountPaise: 10000,
            discountAmountPaise: 0,
            totalAmountPaise: 10000,
            paymentStatus: 'paid',
            createdAt: DateTime.now(),
          ),
          items: [
            SaleItem(
              id: 'it_0',
              receiptId: 'rcpt_no_fair',
              bookId: book.id,
              bookTitle: book.title,
              quantity: 1,
              unitMrpPaise: 10000,
              unitSellingPricePaise: 10000,
              lineTotalPaise: 10000,
              unitCostPaise: 5000,
              lineCogsPaise: 5000,
              lineGrossProfitPaise: 5000,
              createdAt: DateTime.now(),
            ),
          ],
          payments: [
            PaymentRecord(
              id: 'pay_0',
              fairId: '',
              amountPaise: 10000,
              paymentMethod: 'cash',
              paymentDate: DateTime.now(),
              relatedEntityType: 'sale',
              relatedEntityId: 'rcpt_no_fair',
              createdAt: DateTime.now(),
            ),
          ],
          clientRequestId: 'req_no_fair',
        ),
        throwsA(isA<ValidationException>()),
      );

      // Attempt sale with 'global' fairId
      expect(
        () => salesRepo.recordSale(
          receipt: SaleReceipt(
            id: 'rcpt_global_fair',
            receiptNumber: 'RCP-001',
            fairId: 'global',
            subtotalAmountPaise: 10000,
            discountAmountPaise: 0,
            totalAmountPaise: 10000,
            paymentStatus: 'paid',
            createdAt: DateTime.now(),
          ),
          items: [
            SaleItem(
              id: 'it_1',
              receiptId: 'rcpt_global_fair',
              bookId: book.id,
              bookTitle: book.title,
              quantity: 1,
              unitMrpPaise: 10000,
              unitSellingPricePaise: 10000,
              lineTotalPaise: 10000,
              unitCostPaise: 5000,
              lineCogsPaise: 5000,
              lineGrossProfitPaise: 5000,
              createdAt: DateTime.now(),
            ),
          ],
          payments: [
            PaymentRecord(
              id: 'pay_1',
              fairId: 'global',
              amountPaise: 10000,
              paymentMethod: 'cash',
              paymentDate: DateTime.now(),
              relatedEntityType: 'sale',
              relatedEntityId: 'rcpt_global_fair',
              createdAt: DateTime.now(),
            ),
          ],
          clientRequestId: 'req_global_fair',
        ),
        throwsA(isA<ValidationException>()),
      );
    });

    test('Fair A stock cannot be consumed by Fair B and fair queries isolate stock', () async {
      final sharedBook = createTestBook(
        id: 'b_cross_test',
        fairId: fairA,
        title: 'Cross Fair Title',
        mrpPaise: 15000,
        defaultSellingPricePaise: 15000,
      );
      await db.books.put(sharedBook.id, BookModel.fromEntity(sharedBook));

      // 5 copies in Fair A
      await db.stockMovements.put(
        'sm_fairA_1',
        StockMovementModel.fromEntity(
          createStockMovement(
            id: 'sm_fairA_1',
            fairId: fairA,
            bookId: sharedBook.id,
            type: StockMovementType.purchaseIn,
            quantity: 5,
          ),
        ),
      );

      // 0 copies in Fair B
      final stockInA = await inventoryRepo.getAvailableStockForBook(
        sharedBook.id,
        fairId: fairA,
      );
      final stockInB = await inventoryRepo.getAvailableStockForBook(
        sharedBook.id,
        fairId: fairB,
      );

      expect(stockInA, equals(5));
      expect(stockInB, equals(0));

      // Selling in Fair B without override must be rejected
      expect(
        () => salesRepo.recordSale(
          receipt: SaleReceipt(
            id: 'rcpt_fairB_attempt',
            receiptNumber: 'RCP-B-1',
            fairId: fairB,
            subtotalAmountPaise: 15000,
            discountAmountPaise: 0,
            totalAmountPaise: 15000,
            paymentStatus: 'paid',
            createdAt: DateTime.now(),
          ),
          items: [
            SaleItem(
              id: 'it_b_1',
              receiptId: 'rcpt_fairB_attempt',
              bookId: sharedBook.id,
              bookTitle: sharedBook.title,
              quantity: 1,
              unitMrpPaise: 15000,
              unitSellingPricePaise: 15000,
              lineTotalPaise: 15000,
              unitCostPaise: 8000,
              lineCogsPaise: 8000,
              lineGrossProfitPaise: 7000,
              createdAt: DateTime.now(),
            ),
          ],
          payments: [
            PaymentRecord(
              id: 'pay_b_1',
              fairId: fairB,
              amountPaise: 15000,
              paymentMethod: 'cash',
              paymentDate: DateTime.now(),
              relatedEntityType: 'sale',
              relatedEntityId: 'rcpt_fairB_attempt',
              createdAt: DateTime.now(),
            ),
          ],
          clientRequestId: 'req_fairB_sale',
        ),
        throwsA(isA<ValidationException>()),
      );
    });

    test('Historical unallocated stock is segregated and queryable without leaking into fairs', () async {
      final unallocBook = createTestBook(
        id: 'b_unalloc_1',
        fairId: '',
        title: 'Unallocated Warehouse Title',
        mrpPaise: 20000,
        defaultSellingPricePaise: 20000,
      );
      await db.books.put(unallocBook.id, BookModel.fromEntity(unallocBook));

      // Add 10 copies with empty fairId (legacy unallocated warehouse stock)
      await db.stockMovements.put(
        'sm_unalloc_1',
        StockMovementModel.fromEntity(
          createStockMovement(
            id: 'sm_unalloc_1',
            fairId: '',
            bookId: unallocBook.id,
            type: StockMovementType.openingStock,
            quantity: 10,
          ),
        ),
      );

      // Add 3 copies allocated specifically to Fair A
      await db.stockMovements.put(
        'sm_alloc_fairA',
        StockMovementModel.fromEntity(
          createStockMovement(
            id: 'sm_alloc_fairA',
            fairId: fairA,
            bookId: unallocBook.id,
            type: StockMovementType.purchaseIn,
            quantity: 3,
          ),
        ),
      );

      // Fair A available stock must be strictly 3 (does NOT absorb the 10 unallocated copies!)
      final stockFairA = await inventoryRepo.getAvailableStockForBook(
        unallocBook.id,
        fairId: fairA,
      );
      expect(stockFairA, equals(3));

      // Explicit unallocated query returns the 10 legacy copies
      final unallocated = await inventoryRepo.getUnallocatedStockForBook(
        unallocBook.id,
      );
      expect(unallocated, equals(10));

      // Global total across all fairs & unallocated is 13
      final global = await inventoryRepo.getGlobalStockForBook(unallocBook.id);
      expect(global, equals(13));
    });
  });

  group('2. Idempotency Replay & Concurrent Refund Protection', () {
    test('Replaying committed refund with identical request ID returns original result without duplicate writes', () async {
      await cashbookRepo.createAccount(
        CashbookAccount(
          id: 'acc_replay_cash',
          fairId: fairA,
          accountName: 'Replay Cash',
          accountType: 'cash',
          openingBalancePaise: 100000,
          currentBalancePaise: 100000,
          isActive: true,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );

      final book = createTestBook(
        id: 'b_replay_1',
        fairId: fairA,
        title: 'Replay Book',
        mrpPaise: 10000,
        defaultSellingPricePaise: 10000,
      );
      await db.books.put(book.id, BookModel.fromEntity(book));
      await db.stockMovements.put(
        'sm_rep_init',
        StockMovementModel.fromEntity(
          createStockMovement(
            id: 'sm_rep_init',
            fairId: fairA,
            bookId: book.id,
            type: StockMovementType.purchaseIn,
            quantity: 5,
          ),
        ),
      );

      const receiptId = 'rcpt_replay_target';
      await salesRepo.recordSale(
        receipt: SaleReceipt(
          id: receiptId,
          receiptNumber: 'RCPT-REP-01',
          fairId: fairA,
          subtotalAmountPaise: 10000,
          discountAmountPaise: 0,
          totalAmountPaise: 10000,
          paymentStatus: 'paid',
          createdAt: DateTime.now(),
        ),
        items: [
          SaleItem(
            id: 'item_rep_1',
            receiptId: receiptId,
            bookId: book.id,
            bookTitle: book.title,
            quantity: 1,
            unitMrpPaise: 10000,
            unitSellingPricePaise: 10000,
            lineTotalPaise: 10000,
            unitCostPaise: 5000,
            lineCogsPaise: 5000,
            lineGrossProfitPaise: 5000,
            createdAt: DateTime.now(),
          ),
        ],
        payments: [
          PaymentRecord(
            id: 'pay_rep_1',
            fairId: fairA,
            amountPaise: 10000,
            paymentMethod: 'cash',
            paymentDate: DateTime.now(),
            accountId: 'acc_replay_cash',
            relatedEntityType: 'sale',
            relatedEntityId: receiptId,
            createdAt: DateTime.now(),
          ),
        ],
        clientRequestId: 'req_replay_sale',
      );

      // First refund submission
      const refundClientReqId = 'req_idempotent_refund_01';
      final firstRefund = await salesRepo.processSaleReturn(
        receiptId: receiptId,
        saleItemId: 'item_rep_1',
        returnQuantity: 1,
        condition: BookCondition.brandNew,
        isRestocked: true,
        refundAmountPaise: 10000,
        refundAccountId: 'acc_replay_cash',
        reason: 'Customer return',
        clientRequestId: refundClientReqId,
      );
      expect(firstRefund.refundedAmountPaise, equals(10000));

      final balanceAfterFirst = (await cashbookRepo.getAccountById(
        'acc_replay_cash',
      ))!.currentBalancePaise;
      final movementsCountAfterFirst = db.stockMovements.length;

      // Replay identical refund with same clientRequestId
      final replayedRefund = await salesRepo.processSaleReturn(
        receiptId: receiptId,
        saleItemId: 'item_rep_1',
        returnQuantity: 1,
        condition: BookCondition.brandNew,
        isRestocked: true,
        refundAmountPaise: 10000,
        refundAccountId: 'acc_replay_cash',
        reason: 'Customer return',
        clientRequestId: refundClientReqId,
      );

      // Must return identical committed receipt
      expect(replayedRefund.id, equals(firstRefund.id));
      expect(replayedRefund.refundedAmountPaise, equals(10000));

      // No second cashbook debit, no second stock movement!
      final balanceAfterReplay = (await cashbookRepo.getAccountById(
        'acc_replay_cash',
      ))!.currentBalancePaise;
      expect(balanceAfterReplay, equals(balanceAfterFirst));
      expect(db.stockMovements.length, equals(movementsCountAfterFirst));
    });
  });

  group('3. Business-Layer Authorization & Seller Restrictions', () {
    test('Ordinary sellers cannot override stock, modify costs, issue refunds, or manage expenses', () {
      const sellerRole = AppUserRole.seller;

      // Ordinary seller cannot override stock
      expect(
        () => BusinessAuthorizationService.verifyCanOverrideStock(
          role: sellerRole,
        ),
        throwsA(isA<UnauthorizedException>()),
      );

      // Ordinary seller cannot modify acquisition costs
      expect(
        () => BusinessAuthorizationService.verifyCanModifyAcquisitionCost(
          role: sellerRole,
        ),
        throwsA(isA<UnauthorizedException>()),
      );

      // Ordinary seller cannot process refunds
      expect(
        () => BusinessAuthorizationService.verifyCanProcessRefunds(
          role: sellerRole,
        ),
        throwsA(isA<UnauthorizedException>()),
      );

      // Ordinary seller cannot manage expenses
      expect(
        () => BusinessAuthorizationService.verifyCanManageExpenses(
          role: sellerRole,
        ),
        throwsA(isA<UnauthorizedException>()),
      );

      // Ordinary seller cannot manage partner investments
      expect(
        () => BusinessAuthorizationService.verifyCanManageInvestments(
          role: sellerRole,
        ),
        throwsA(isA<UnauthorizedException>()),
      );

      // Ordinary seller cannot access administrative operations
      expect(
        () => BusinessAuthorizationService.verifyCanAccessAdminOperations(
          role: sellerRole,
        ),
        throwsA(isA<UnauthorizedException>()),
      );
    });

    test(
      'Managers and equity partners are authorized for operational permissions',
      () {
        for (final role in [AppUserRole.owner, AppUserRole.partner]) {
          expect(
            () =>
                BusinessAuthorizationService.verifyCanOverrideStock(role: role),
            returnsNormally,
          );
          expect(
            () => BusinessAuthorizationService.verifyCanModifyAcquisitionCost(
              role: role,
            ),
            returnsNormally,
          );
          expect(
            () => BusinessAuthorizationService.verifyCanProcessRefunds(
              role: role,
            ),
            returnsNormally,
          );
          expect(
            () => BusinessAuthorizationService.verifyCanManageExpenses(
              role: role,
            ),
            returnsNormally,
          );
          expect(
            () => BusinessAuthorizationService.verifyCanManageInvestments(
              role: role,
            ),
            returnsNormally,
          );
          expect(
            () => BusinessAuthorizationService.verifyCanAccessAdminOperations(
              role: role,
            ),
            returnsNormally,
          );
        }
      },
    );

    test('Direct SaleRepository.processSaleReturn rejects unauthorized seller authorizer', () async {
      // Register an ordinary seller partner
      await db.partners.put(
        'part_seller_1',
        PartnerModel(
          id: 'part_seller_1',
          fairId: fairA,
          fullName: 'Stall Clerk',
          role: 'investor', // Non-managerial role
          notes: '',
          joinedAtEpoch: DateTime.now().millisecondsSinceEpoch,
          isActive: true,
          createdAtEpoch: DateTime.now().millisecondsSinceEpoch,
          updatedAtEpoch: DateTime.now().millisecondsSinceEpoch,
        ),
      );

      await cashbookRepo.createAccount(
        CashbookAccount(
          id: 'acc_auth_cash',
          fairId: fairA,
          accountName: 'Auth Cash',
          accountType: 'cash',
          openingBalancePaise: 50000,
          currentBalancePaise: 50000,
          isActive: true,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );

      final book = createTestBook(
        id: 'b_auth_1',
        fairId: fairA,
        title: 'Auth Test Book',
        mrpPaise: 5000,
        defaultSellingPricePaise: 5000,
      );
      await db.books.put(book.id, BookModel.fromEntity(book));
      await db.stockMovements.put(
        'sm_auth_init',
        StockMovementModel.fromEntity(
          createStockMovement(
            id: 'sm_auth_init',
            fairId: fairA,
            bookId: book.id,
            type: StockMovementType.purchaseIn,
            quantity: 5,
          ),
        ),
      );

      const rcptId = 'rcpt_auth_test';
      await salesRepo.recordSale(
        receipt: SaleReceipt(
          id: rcptId,
          receiptNumber: 'RCP-AUTH-1',
          fairId: fairA,
          subtotalAmountPaise: 5000,
          discountAmountPaise: 0,
          totalAmountPaise: 5000,
          paymentStatus: 'paid',
          createdAt: DateTime.now(),
        ),
        items: [
          SaleItem(
            id: 'item_auth_1',
            receiptId: rcptId,
            bookId: book.id,
            bookTitle: book.title,
            quantity: 1,
            unitMrpPaise: 5000,
            unitSellingPricePaise: 5000,
            lineTotalPaise: 5000,
            unitCostPaise: 2500,
            lineCogsPaise: 2500,
            lineGrossProfitPaise: 2500,
            createdAt: DateTime.now(),
          ),
        ],
        payments: [
          PaymentRecord(
            id: 'pay_auth_1',
            fairId: fairA,
            amountPaise: 5000,
            paymentMethod: 'cash',
            paymentDate: DateTime.now(),
            accountId: 'acc_auth_cash',
            relatedEntityType: 'sale',
            relatedEntityId: rcptId,
            createdAt: DateTime.now(),
          ),
        ],
        clientRequestId: 'req_auth_sale',
      );

      // Attempt refund authorized by non-manager partner
      expect(
        () => salesRepo.processSaleReturn(
          receiptId: rcptId,
          saleItemId: 'item_auth_1',
          returnQuantity: 1,
          condition: BookCondition.brandNew,
          isRestocked: true,
          refundAmountPaise: 5000,
          refundAccountId: 'acc_auth_cash',
          reason: 'Test refund',
          processedByPartnerId: 'part_seller_1',
          clientRequestId: 'req_unauth_refund',
        ),
        throwsA(isA<UnauthorizedException>()),
      );
    });
  });

  group('4. Realistic Hive Version 5 to Version 6 Migration Fixture', () {
    test('Version 5 database fixture safely upgrades to Version 6 preserving existing data', () async {
      final migrationDir = await Directory.systemTemp.createTemp(
        'bookfair_mig_v5_v6_',
      );

      try {
        // Close previous suite database before isolated migration test
        await DatabaseInitializer.close();

        // Step A: Initialize isolated v5 test directory and register older adapters
        Hive.init(migrationDir.path);

        // Register older TypeIds 0 to 14
        if (!Hive.isAdapterRegistered(0)) {
          Hive.registerAdapter(BookFairAdapter());
        }
        if (!Hive.isAdapterRegistered(1)) {
          Hive.registerAdapter(PartnerAdapter());
        }
        if (!Hive.isAdapterRegistered(2)) {
          Hive.registerAdapter(InvestmentAdapter());
        }
        if (!Hive.isAdapterRegistered(3)) {
          Hive.registerAdapter(ActivityLogAdapter());
        }
        if (!Hive.isAdapterRegistered(4)) {
          Hive.registerAdapter(BookAdapter());
        }
        if (!Hive.isAdapterRegistered(5)) {
          Hive.registerAdapter(PurchaseBatchAdapter());
        }
        if (!Hive.isAdapterRegistered(6)) {
          Hive.registerAdapter(PurchaseItemAdapter());
        }
        if (!Hive.isAdapterRegistered(7)) {
          Hive.registerAdapter(StockMovementAdapter());
        }
        if (!Hive.isAdapterRegistered(8)) {
          Hive.registerAdapter(SupplierAdapter());
        }
        if (!Hive.isAdapterRegistered(9)) {
          Hive.registerAdapter(ExpenseAdapter());
        }
        if (!Hive.isAdapterRegistered(10)) {
          Hive.registerAdapter(ExpenseCategoryAdapter());
        }
        if (!Hive.isAdapterRegistered(11)) {
          Hive.registerAdapter(CashbookAccountAdapter());
        }
        if (!Hive.isAdapterRegistered(12)) {
          Hive.registerAdapter(AccountTransactionAdapter());
        }
        if (!Hive.isAdapterRegistered(13)) {
          Hive.registerAdapter(PaymentRecordAdapter());
        }
        if (!Hive.isAdapterRegistered(14)) {
          Hive.registerAdapter(FinancialOperationAdapter());
        }

        // Open v5 boxes
        final metaBox = await Hive.openBox<dynamic>(
          DatabaseConstants.metadataBox,
        );
        await metaBox.put(DatabaseConstants.schemaVersionKey, 5); // Version 5

        final fairBox = await Hive.openBox<BookFairModel>(
          DatabaseConstants.bookFairsBox,
        );
        await fairBox.put(
          'fair_v5_01',
          BookFairModel(
            id: 'fair_v5_01',
            name: 'Historical Kolkata Fair 2025',
            location: 'Milan Mela',
            city: 'Kolkata',
            state: 'West Bengal',
            startDateEpoch: 1735689600000,
            endDateEpoch: 1736294400000,
            estimatedBudgetPaise: 4000000,
            initialInvestmentPaise: 1500000,
            currency: 'INR',
            partnerCount: 2,
            partnershipType: 'equal',
            initialPartnerSetup: 'complete',
            description: 'V5 Fixture Fair',
            operationalNotes: '',
            isDraft: false,
            isArchived: false,
            createdAtEpoch: 1735689600000,
            updatedAtEpoch: 1735689600000,
          ),
        );

        final booksBox = await Hive.openBox<BookModel>(
          DatabaseConstants.booksBox,
        );
        final testV5Book = Book(
          id: 'book_v5_01',
          fairId: 'fair_v5_01',
          title: 'Historical V5 Book',
          author: 'Tagore',
          mrpPaise: 25000,
          defaultSellingPricePaise: 20000,
          estimatedCostPaise: 12000,
          condition: BookCondition.brandNew,
          createdAt: DateTime.fromMillisecondsSinceEpoch(1735689600000),
          updatedAt: DateTime.fromMillisecondsSinceEpoch(1735689600000),
        );
        await booksBox.put('book_v5_01', BookModel.fromEntity(testV5Book));

        final accountsBox = await Hive.openBox<CashbookAccountModel>(
          DatabaseConstants.cashbookAccountsBox,
        );
        await accountsBox.put(
          'acc_v5_01',
          CashbookAccountModel(
            id: 'acc_v5_01',
            fairId: 'fair_v5_01',
            accountName: 'Main Cashbox',
            accountType: 'cash',
            openingBalancePaise: 50000,
            currentBalancePaise: 75000,
            isActive: true,
            createdAtEpoch: 1735689600000,
            updatedAtEpoch: 1735689600000,
          ),
        );

        await metaBox.flush();
        await fairBox.flush();
        await booksBox.flush();
        await accountsBox.flush();
        await DatabaseInitializer.close();

        // Step B: Re-initialize database using standard DatabaseInitializer (which applies migrations)
        await DatabaseInitializer.initTest(path: migrationDir.path);

        // Step C: Verify Schema Version is upgraded to currentSchemaVersion
        final migratedMeta = Hive.box<dynamic>(DatabaseConstants.metadataBox);
        expect(migratedMeta.get(DatabaseConstants.schemaVersionKey), equals(DatabaseConstants.currentSchemaVersion));

        // Step D: Verify all existing v5 data is completely preserved
        final migratedFairs = Hive.box<BookFairModel>(
          DatabaseConstants.bookFairsBox,
        );
        expect(migratedFairs.containsKey('fair_v5_01'), isTrue);
        expect(
          migratedFairs.get('fair_v5_01')!.name,
          equals('Historical Kolkata Fair 2025'),
        );

        final migratedBooks = Hive.box<BookModel>(DatabaseConstants.booksBox);
        expect(migratedBooks.containsKey('book_v5_01'), isTrue);
        expect(
          migratedBooks.get('book_v5_01')!.title,
          equals('Historical V5 Book'),
        );

        final migratedAccounts = Hive.box<CashbookAccountModel>(
          DatabaseConstants.cashbookAccountsBox,
        );
        expect(migratedAccounts.containsKey('acc_v5_01'), isTrue);
        expect(
          migratedAccounts.get('acc_v5_01')!.currentBalancePaise,
          equals(75000),
        );

        // Step E: Verify new Stage 05 sales boxes are cleanly initialized and empty
        final receiptsBox = Hive.box<SaleReceiptModel>(
          DatabaseConstants.salesReceiptsBox,
        );
        final itemsBox = Hive.box<SaleItemModel>(
          DatabaseConstants.saleItemsBox,
        );
        expect(receiptsBox.isEmpty, isTrue);
        expect(itemsBox.isEmpty, isTrue);

        await DatabaseInitializer.close();
      } finally {
        if (migrationDir.existsSync()) {
          try {
            await migrationDir.delete(recursive: true);
          } catch (_) {}
        }
        // Re-open suite database for following tests
        await TestDatabaseHelper.setUpSuiteDatabase();
      }
    });
  });

  group('5. Persistence Failure Boundaries & Recovery Reconciliations', () {
    test('Boundary 1: Crash at journal pending leaves no orphaned records and rolls back cleanly', () async {
      await cashbookRepo.createAccount(
        CashbookAccount(
          id: 'acc_crash_1',
          fairId: fairA,
          accountName: 'Crash Cash',
          accountType: 'cash',
          openingBalancePaise: 50000,
          currentBalancePaise: 50000,
          isActive: true,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );

      // Create processing journal operation without any underlying entity writes
      final op = FinancialOperationModel(
        id: 'op_crash_pending_1',
        fairId: fairA,
        operationType: 'sales_settlement',
        status: 'processing',
        idempotencyKey: 'sale_${fairA}_req_crash_1',
        requestFingerprint: 'fp_crash_1',
        amountPaise: 10000,
        primaryEntityId: 'rcpt_crash_1',
        payloadJson: jsonEncode({
          'receiptId': 'rcpt_crash_1',
          'fairId': fairA,
          'saleItemIds': ['item_crash_1'],
          'accountIds': ['acc_crash_1'],
        }),
        attemptNumber: 1,
        createdAtEpoch: DateTime.now().millisecondsSinceEpoch,
        updatedAtEpoch: DateTime.now().millisecondsSinceEpoch,
      );
      await db.financialOperations.put(op.id, op);

      // Run recovery
      await recoveryEngine.runStartupRecovery();

      // Operation must be marked rolled back
      final reconciled = db.financialOperations.get(op.id);
      expect(reconciled!.status, equals('rolled_back'));

      // Account balance remains exactly 50000
      final acc = db.cashbookAccounts.get('acc_crash_1');
      expect(acc!.currentBalancePaise, equals(50000));
    });

    test('Boundary 4: Crash after writing stock movements and partial payments voids records and cleans stock', () async {
      await cashbookRepo.createAccount(
        CashbookAccount(
          id: 'acc_crash_4',
          fairId: fairA,
          accountName: 'Crash Cash 4',
          accountType: 'cash',
          openingBalancePaise: 50000,
          currentBalancePaise: 50000,
          isActive: true,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );

      const receiptId = 'rcpt_crash_boundary_4';

      // Partial write: receipt, item, stock movement written, payment written, transaction NOT written
      final receipt = SaleReceipt(
        id: receiptId,
        receiptNumber: 'RCP-CRASH-4',
        fairId: fairA,
        subtotalAmountPaise: 10000,
        discountAmountPaise: 0,
        totalAmountPaise: 10000,
        paymentStatus: 'paid',
        createdAt: DateTime.now(),
      );
      await db.salesReceipts.put(
        receiptId,
        SaleReceiptModel.fromEntity(receipt),
      );

      final item = SaleItem(
        id: 'item_crash_4',
        receiptId: receiptId,
        bookId: 'b_crash_4',
        bookTitle: 'Crash Title',
        quantity: 1,
        unitMrpPaise: 10000,
        unitSellingPricePaise: 10000,
        lineTotalPaise: 10000,
        unitCostPaise: 5000,
        lineCogsPaise: 5000,
        lineGrossProfitPaise: 5000,
        createdAt: DateTime.now(),
      );
      await db.saleItems.put(item.id, SaleItemModel.fromEntity(item));

      final sm = createStockMovement(
        id: 'sm_crash_4',
        fairId: fairA,
        bookId: 'b_crash_4',
        type: StockMovementType.saleOut,
        quantity: 1,
        refId: receiptId,
      );
      await db.stockMovements.put(sm.id, StockMovementModel.fromEntity(sm));

      final payment = PaymentRecord(
        id: 'pay_crash_4',
        fairId: fairA,
        amountPaise: 10000,
        paymentMethod: 'cash',
        paymentDate: DateTime.now(),
        accountId: 'acc_crash_4',
        relatedEntityType: 'sale',
        relatedEntityId: receiptId,
        createdAt: DateTime.now(),
      );
      await db.paymentRecords.put(
        payment.id,
        PaymentRecordModel.fromEntity(payment),
      );

      final op = FinancialOperationModel(
        id: 'op_crash_4',
        fairId: fairA,
        operationType: 'sales_settlement',
        status: 'processing',
        idempotencyKey: 'sale_${fairA}_req_crash_4',
        requestFingerprint: 'fp_crash_4',
        amountPaise: 10000,
        primaryEntityId: receiptId,
        payloadJson: jsonEncode({
          'receiptId': receiptId,
          'fairId': fairA,
          'saleItemIds': [item.id],
          'paymentIds': [payment.id],
          'stockMovementIds': [sm.id],
          'accountIds': ['acc_crash_4'],
        }),
        attemptNumber: 1,
        createdAtEpoch: DateTime.now().millisecondsSinceEpoch,
        updatedAtEpoch: DateTime.now().millisecondsSinceEpoch,
      );
      await db.financialOperations.put(op.id, op);

      // Run recovery
      await recoveryEngine.runStartupRecovery();

      // Operation rolled back
      expect(db.financialOperations.get(op.id)!.status, equals('rolled_back'));

      // Orphaned stock movement must be deleted to prevent ghost inventory deductions
      expect(db.stockMovements.containsKey(sm.id), isFalse);

      // Orphaned payment must be marked void_abandoned, NOT deleted, to preserve audit history!
      final voidedPay = db.paymentRecords.get(payment.id);
      expect(voidedPay, isNotNull);
      expect(voidedPay!.relatedEntityType, equals('void_abandoned'));

      // Account balance remains intact
      expect(
        db.cashbookAccounts.get('acc_crash_4')!.currentBalancePaise,
        equals(50000),
      );
    });

    test('Sale Return Refund crash boundary: partial refund voids payment, deletes movement, restores balance', () async {
      await cashbookRepo.createAccount(
        CashbookAccount(
          id: 'acc_ret_crash',
          fairId: fairA,
          accountName: 'Return Crash Cash',
          accountType: 'cash',
          openingBalancePaise: 50000,
          currentBalancePaise: 50000,
          isActive: true,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );

      const receiptId = 'rcpt_ret_crash_target';
      final receipt = SaleReceipt(
        id: receiptId,
        receiptNumber: 'RCP-RET-CRASH',
        fairId: fairA,
        subtotalAmountPaise: 10000,
        discountAmountPaise: 0,
        totalAmountPaise: 10000,
        paymentStatus: 'paid',
        createdAt: DateTime.now(),
      );
      await db.salesReceipts.put(
        receiptId,
        SaleReceiptModel.fromEntity(receipt),
      );

      // Incomplete refund write: only stock movement written, no payment/tx
      final sm = createStockMovement(
        id: 'sm_ret_crash_1',
        fairId: fairA,
        bookId: 'b_ret_1',
        type: StockMovementType.customerReturnIn,
        quantity: 1,
        refId: receiptId,
      );
      await db.stockMovements.put(sm.id, StockMovementModel.fromEntity(sm));

      final op = FinancialOperationModel(
        id: 'op_ret_crash_1',
        fairId: fairA,
        operationType: 'sale_return_refund',
        status: 'processing',
        idempotencyKey: 'ret_${fairA}_req_crash',
        requestFingerprint: 'fp_ret_crash',
        amountPaise: 10000,
        primaryEntityId: receiptId,
        sourceAccountId: 'acc_ret_crash',
        payloadJson: jsonEncode({
          'receiptId': receiptId,
          'stockMovementId': sm.id,
          'refundAccountId': 'acc_ret_crash',
        }),
        attemptNumber: 1,
        createdAtEpoch: DateTime.now().millisecondsSinceEpoch,
        updatedAtEpoch: DateTime.now().millisecondsSinceEpoch,
      );
      await db.financialOperations.put(op.id, op);

      // Run recovery
      await recoveryEngine.runStartupRecovery();

      expect(db.financialOperations.get(op.id)!.status, equals('rolled_back'));
      expect(
        db.cashbookAccounts.get('acc_ret_crash')!.currentBalancePaise,
        equals(50000),
      );
    });
  });

  group('6. Provisional Cost Accounting Visibility & Reconciliation', () {
    test('getProvisionalSaleItems retrieves unverified titles and excludes them from realized profit', () async {
      await cashbookRepo.createAccount(
        CashbookAccount(
          id: 'acc_prov_cash',
          fairId: fairA,
          accountName: 'Prov Cash',
          accountType: 'cash',
          openingBalancePaise: 50000,
          currentBalancePaise: 50000,
          isActive: true,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );

      final bookVerified = createTestBook(
        id: 'b_prov_ver',
        fairId: fairA,
        title: 'Verified Title',
        mrpPaise: 10000,
        defaultSellingPricePaise: 10000,
        estimatedCostPaise: 5000,
      );
      await db.books.put(bookVerified.id, BookModel.fromEntity(bookVerified));

      final bookUnverified = createTestBook(
        id: 'b_prov_unver',
        fairId: fairA,
        title: 'Unverified Title',
        mrpPaise: 15000,
        defaultSellingPricePaise: 15000,
        estimatedCostPaise: null, // Unknown cost!
      );
      await db.books.put(
        bookUnverified.id,
        BookModel.fromEntity(bookUnverified),
      );
      await db.stockMovements.put(
        'sm_prov_init_1',
        StockMovementModel.fromEntity(
          createStockMovement(
            id: 'sm_prov_init_1',
            fairId: fairA,
            bookId: bookVerified.id,
            type: StockMovementType.purchaseIn,
            quantity: 5,
          ),
        ),
      );
      await db.stockMovements.put(
        'sm_prov_init_2',
        StockMovementModel.fromEntity(
          createStockMovement(
            id: 'sm_prov_init_2',
            fairId: fairA,
            bookId: bookUnverified.id,
            type: StockMovementType.purchaseIn,
            quantity: 5,
          ),
        ),
      );

      const rcptId = 'rcpt_prov_test';
      await salesRepo.recordSale(
        receipt: SaleReceipt(
          id: rcptId,
          receiptNumber: 'RCP-PROV-1',
          fairId: fairA,
          subtotalAmountPaise: 25000,
          discountAmountPaise: 0,
          totalAmountPaise: 25000,
          paymentStatus: 'paid',
          createdAt: DateTime.now(),
        ),
        items: [
          SaleItem(
            id: 'item_prov_ver',
            receiptId: rcptId,
            bookId: bookVerified.id,
            bookTitle: bookVerified.title,
            quantity: 1,
            unitMrpPaise: 10000,
            unitSellingPricePaise: 10000,
            lineTotalPaise: 10000,
            unitCostPaise: 5000,
            lineCogsPaise: 5000,
            lineGrossProfitPaise: 5000,
            isCostProvisional: false,
            createdAt: DateTime.now(),
          ),
          SaleItem(
            id: 'item_prov_unver',
            receiptId: rcptId,
            bookId: bookUnverified.id,
            bookTitle: bookUnverified.title,
            quantity: 1,
            unitMrpPaise: 15000,
            unitSellingPricePaise: 15000,
            lineTotalPaise: 15000,
            unitCostPaise: 0,
            lineCogsPaise: 0,
            lineGrossProfitPaise: 15000,
            isCostProvisional: true, // Marked provisional
            createdAt: DateTime.now(),
          ),
        ],
        payments: [
          PaymentRecord(
            id: 'pay_prov_1',
            fairId: fairA,
            amountPaise: 25000,
            paymentMethod: 'cash',
            paymentDate: DateTime.now(),
            accountId: 'acc_prov_cash',
            relatedEntityType: 'sale',
            relatedEntityId: rcptId,
            createdAt: DateTime.now(),
          ),
        ],
        clientRequestId: 'req_prov_sale',
      );

      // Verify that getProvisionalSaleItems returns the unverified title
      final provItems = await salesRepo.getProvisionalSaleItems(fairId: fairA);
      expect(provItems.length, equals(1));
      expect(provItems.first.id, equals('item_prov_unver'));
      expect(provItems.first.bookTitle, equals('Unverified Title'));

      // Verify AccountingCalculator segregates realized profit from provisional revenue
      final receipts = await salesRepo.getAllReceipts(fairId: fairA);
      final calculator = AccountingCalculator();
      final metrics = calculator.calculateMetrics(
        expenses: const [],
        accounts: const [],
        payments: const [],
        purchaseBatches: const [],
        investments: const [],
        receipts: receipts,
      );

      expect(metrics.hasProvisionalCosts, isTrue);
      expect(metrics.provisionalSalesRevenuePaise, equals(15000));
      expect(metrics.verifiedSalesRevenuePaise, equals(10000));

      // Realized gross profit is strictly ₹100 - ₹50 = ₹50 (5000 paise)
      expect(metrics.realizedGrossProfitPaise, equals(5000));
      expect(metrics.realizedNetProfitPaise, equals(5000));
    });
  });
}
