import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:bookfair_manager/core/database/app_database.dart';
import 'package:bookfair_manager/features/accounting/domain/services/accounting_calculator.dart';
import 'package:bookfair_manager/features/book_fairs/data/datasources/book_fair_local_datasource.dart';
import 'package:bookfair_manager/features/book_fairs/data/models/book_fair_model.dart';
import 'package:bookfair_manager/features/book_fairs/data/repositories/activity_log_repository_impl.dart';
import 'package:bookfair_manager/features/cashbook/data/datasources/cashbook_local_datasource.dart';
import 'package:bookfair_manager/features/cashbook/data/datasources/financial_operation_local_datasource.dart';
import 'package:bookfair_manager/features/cashbook/data/models/account_transaction_model.dart';
import 'package:bookfair_manager/features/cashbook/data/models/financial_operation_model.dart';
import 'package:bookfair_manager/features/cashbook/data/repositories/cashbook_repository_impl.dart';
import 'package:bookfair_manager/features/cashbook/domain/entities/account_transaction.dart';
import 'package:bookfair_manager/features/cashbook/domain/entities/cashbook_account.dart';
import 'package:bookfair_manager/features/cashbook/domain/services/financial_operation_coordinator.dart';
import 'package:bookfair_manager/features/cashbook/domain/services/financial_recovery_engine.dart';
import 'package:bookfair_manager/features/expenses/domain/entities/expense.dart';
import 'package:bookfair_manager/features/inventory/data/datasources/inventory_local_datasource.dart';
import 'package:bookfair_manager/features/inventory/data/models/book_model.dart';
import 'package:bookfair_manager/features/inventory/data/models/stock_movement_model.dart';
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
  const testFairId = 'fair_audit_01';
  const testFairBId = 'fair_audit_02';

  setUpAll(() async {
    await TestDatabaseHelper.setUpSuiteDatabase();
  });

  tearDownAll(() async {
    await TestDatabaseHelper.tearDownSuiteDatabase();
  });

  setUp(() async {
    await TestDatabaseHelper.resetDatabase();
    for (final fId in [testFairId, testFairBId]) {
      await db.bookFairs.put(
        fId,
        BookFairModel(
          id: fId,
          name: 'Audit Fair $fId',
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
          partnerCount: 2,
          partnershipType: 'equal',
          initialPartnerSetup: 'complete',
          description: 'Audit Fair',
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
      author: 'Test Author',
      mrpPaise: mrpPaise,
      defaultSellingPricePaise: defaultSellingPricePaise,
      estimatedCostPaise: estimatedCostPaise,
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
      createdAt: DateTime.now(),
    );
  }

  group('AUDIT A — Concurrency & Multi-Resource Locking', () {
    test('A.1 Deterministic resource locking order prevents deadlocks and serializes operations', () async {
      final keys1 = ['sale:rcpt_1', 'account:acc_cash', 'book:book_1'];
      final keys2 = ['book:book_1', 'sale:rcpt_1', 'account:acc_cash'];

      // Both must acquire in alphabetical order: account:acc_cash, book:book_1, sale:rcpt_1
      var executionOrder = <int>[];
      await Future.wait([
        coordinator.withResourceLocks(
          resourceKeys: keys1,
          action: () async {
            await Future.delayed(const Duration(milliseconds: 20));
            executionOrder.add(1);
          },
        ),
        coordinator.withResourceLocks(
          resourceKeys: keys2,
          action: () async {
            executionOrder.add(2);
          },
        ),
      ]);

      expect(executionOrder, equals([1, 2]));
    });

    test('A.2 Two concurrent sales competing for the last copy: exactly one succeeds, one fails with ValidationException', () async {
      await cashbookRepo.createAccount(
        CashbookAccount(
          id: 'acc_concur_cash',
          fairId: testFairId,
          accountName: 'Counter Cashbox',
          accountType: 'cash',
          openingBalancePaise: 100000,
          currentBalancePaise: 100000,
          isActive: true,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );

      final book = createTestBook(
        id: 'book_concur_1',
        fairId: testFairId,
        title: 'Only One Copy Left',
        mrpPaise: 30000,
        defaultSellingPricePaise: 30000,
        estimatedCostPaise: 15000,
      );
      await db.books.put(book.id, BookModel.fromEntity(book));

      // Stock is exactly 1 copy
      final initSm = createStockMovement(
        id: 'sm_concur_init',
        fairId: testFairId,
        bookId: book.id,
        type: StockMovementType.purchaseIn,
        quantity: 1,
      );
      await db.stockMovements.put(
        initSm.id,
        StockMovementModel.fromEntity(initSm),
      );

      SaleReceipt makeReceipt(String id, String num) => SaleReceipt(
        id: id,
        receiptNumber: num,
        fairId: testFairId,
        subtotalAmountPaise: 30000,
        discountAmountPaise: 0,
        totalAmountPaise: 30000,
        tenderedAmountPaise: 30000,
        changeAmountPaise: 0,
        refundedAmountPaise: 0,
        paymentStatus: 'paid',
        createdAt: DateTime.now(),
      );

      SaleItem makeItem(String id, String rcptId) => SaleItem(
        id: id,
        receiptId: rcptId,
        bookId: book.id,
        bookTitle: book.title,
        quantity: 1,
        unitMrpPaise: 30000,
        unitSellingPricePaise: 30000,
        itemDiscountPaise: 0,
        lineTotalPaise: 30000,
        unitCostPaise: 15000,
        lineCogsPaise: 15000,
        lineGrossProfitPaise: 15000,
        allocatedReceiptDiscountPaise: 0,
        condition: 'Brand New',
        isUnverifiedStock: false,
        createdAt: DateTime.now(),
      );

      PaymentRecord makePayment(String id, String rcptId) => PaymentRecord(
        id: id,
        fairId: testFairId,
        amountPaise: 30000,
        paymentMethod: 'cash',
        paymentDate: DateTime.now(),
        accountId: 'acc_concur_cash',
        relatedEntityType: 'sale',
        relatedEntityId: rcptId,
        createdAt: DateTime.now(),
      );

      final results = await Future.wait([
        salesRepo
            .recordSale(
              receipt: makeReceipt('rcpt_c1', 'RCPT-C1'),
              items: [makeItem('item_c1', 'rcpt_c1')],
              payments: [makePayment('pay_c1', 'rcpt_c1')],
              clientRequestId: 'req_concur_1',
            )
            .then((r) => 'SUCCESS')
            .catchError((e) => 'FAILED: $e'),
        salesRepo
            .recordSale(
              receipt: makeReceipt('rcpt_c2', 'RCPT-C2'),
              items: [makeItem('item_c2', 'rcpt_c2')],
              payments: [makePayment('pay_c2', 'rcpt_c2')],
              clientRequestId: 'req_concur_2',
            )
            .then((r) => 'SUCCESS')
            .catchError((e) => 'FAILED: $e'),
      ]);

      expect(results.where((r) => r == 'SUCCESS').length, equals(1));
      expect(results.where((r) => r.startsWith('FAILED')).length, equals(1));

      // Stock must be exactly 0, never negative
      final remainingStock = await inventoryRepo.getAvailableStockForBook(
        book.id,
        fairId: testFairId,
      );
      expect(remainingStock, equals(0));

      // Exactly one receipt saved
      final allReceipts = await salesRepo.getAllReceipts(fairId: testFairId);
      expect(allReceipts.length, equals(1));

      // Cash account credited exactly once (₹1,000 opening + ₹300 = ₹1,300)
      final account = await cashbookRepo.getAccountById('acc_concur_cash');
      expect(account!.currentBalancePaise, equals(130000));
    });

    test('A.3 Concurrent sales crediting the same cash account both commit without lost updates', () async {
      await cashbookRepo.createAccount(
        CashbookAccount(
          id: 'acc_shared_cash',
          fairId: testFairId,
          accountName: 'Shared Register',
          accountType: 'cash',
          openingBalancePaise: 500000, // ₹5,000
          currentBalancePaise: 500000,
          isActive: true,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );

      final bookA = createTestBook(
        id: 'book_shared_A',
        fairId: testFairId,
        title: 'Title A',
        mrpPaise: 20000,
        defaultSellingPricePaise: 20000,
        estimatedCostPaise: 10000,
      );
      final bookB = createTestBook(
        id: 'book_shared_B',
        fairId: testFairId,
        title: 'Title B',
        mrpPaise: 30000,
        defaultSellingPricePaise: 30000,
        estimatedCostPaise: 15000,
      );
      await db.books.put(bookA.id, BookModel.fromEntity(bookA));
      await db.books.put(bookB.id, BookModel.fromEntity(bookB));

      await db.stockMovements.put(
        'sm_A',
        StockMovementModel.fromEntity(
          createStockMovement(
            id: 'sm_A',
            fairId: testFairId,
            bookId: bookA.id,
            type: StockMovementType.purchaseIn,
            quantity: 10,
          ),
        ),
      );
      await db.stockMovements.put(
        'sm_B',
        StockMovementModel.fromEntity(
          createStockMovement(
            id: 'sm_B',
            fairId: testFairId,
            bookId: bookB.id,
            type: StockMovementType.purchaseIn,
            quantity: 10,
          ),
        ),
      );

      // Two concurrent sales: Sale A = ₹200, Sale B = ₹300
      await Future.wait([
        salesRepo.recordSale(
          receipt: SaleReceipt(
            id: 'rcpt_sh_A',
            receiptNumber: 'RCPT-SHA',
            fairId: testFairId,
            subtotalAmountPaise: 20000,
            discountAmountPaise: 0,
            totalAmountPaise: 20000,
            tenderedAmountPaise: 20000,
            changeAmountPaise: 0,
            refundedAmountPaise: 0,
            paymentStatus: 'paid',
            createdAt: DateTime.now(),
          ),
          items: [
            SaleItem(
              id: 'item_sh_A',
              receiptId: 'rcpt_sh_A',
              bookId: bookA.id,
              bookTitle: bookA.title,
              quantity: 1,
              unitMrpPaise: 20000,
              unitSellingPricePaise: 20000,
              itemDiscountPaise: 0,
              lineTotalPaise: 20000,
              unitCostPaise: 10000,
              lineCogsPaise: 10000,
              lineGrossProfitPaise: 10000,
              allocatedReceiptDiscountPaise: 0,
              condition: 'Brand New',
              createdAt: DateTime.now(),
            ),
          ],
          payments: [
            PaymentRecord(
              id: 'pay_sh_A',
              fairId: testFairId,
              amountPaise: 20000,
              paymentMethod: 'cash',
              paymentDate: DateTime.now(),
              accountId: 'acc_shared_cash',
              relatedEntityType: 'sale',
              relatedEntityId: 'rcpt_sh_A',
              createdAt: DateTime.now(),
            ),
          ],
          clientRequestId: 'req_sh_A',
        ),
        salesRepo.recordSale(
          receipt: SaleReceipt(
            id: 'rcpt_sh_B',
            receiptNumber: 'RCPT-SHB',
            fairId: testFairId,
            subtotalAmountPaise: 30000,
            discountAmountPaise: 0,
            totalAmountPaise: 30000,
            tenderedAmountPaise: 30000,
            changeAmountPaise: 0,
            refundedAmountPaise: 0,
            paymentStatus: 'paid',
            createdAt: DateTime.now(),
          ),
          items: [
            SaleItem(
              id: 'item_sh_B',
              receiptId: 'rcpt_sh_B',
              bookId: bookB.id,
              bookTitle: bookB.title,
              quantity: 1,
              unitMrpPaise: 30000,
              unitSellingPricePaise: 30000,
              itemDiscountPaise: 0,
              lineTotalPaise: 30000,
              unitCostPaise: 15000,
              lineCogsPaise: 15000,
              lineGrossProfitPaise: 15000,
              allocatedReceiptDiscountPaise: 0,
              condition: 'Brand New',
              createdAt: DateTime.now(),
            ),
          ],
          payments: [
            PaymentRecord(
              id: 'pay_sh_B',
              fairId: testFairId,
              amountPaise: 30000,
              paymentMethod: 'cash',
              paymentDate: DateTime.now(),
              accountId: 'acc_shared_cash',
              relatedEntityType: 'sale',
              relatedEntityId: 'rcpt_sh_B',
              createdAt: DateTime.now(),
            ),
          ],
          clientRequestId: 'req_sh_B',
        ),
      ]);

      // Final balance must strictly equal ₹5,000 + ₹200 + ₹300 = ₹5,500 (550000 paise)
      final account = await cashbookRepo.getAccountById('acc_shared_cash');
      expect(account!.currentBalancePaise, equals(550000));
    });

    test('A.4 Concurrent refund attempts against same receipt/item: total refunded never exceeds sold quantity/amount', () async {
      await cashbookRepo.createAccount(
        CashbookAccount(
          id: 'acc_ref_cash',
          fairId: testFairId,
          accountName: 'Refund Cash',
          accountType: 'cash',
          openingBalancePaise: 500000,
          currentBalancePaise: 500000,
          isActive: true,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );

      final book = createTestBook(
        id: 'b_ref_01',
        fairId: testFairId,
        title: 'Single Sale Item Book',
        mrpPaise: 10000,
        defaultSellingPricePaise: 10000,
        estimatedCostPaise: 5000,
      );
      await db.books.put(book.id, BookModel.fromEntity(book));

      await db.stockMovements.put(
        'sm_ref_init',
        StockMovementModel.fromEntity(
          createStockMovement(
            id: 'sm_ref_init',
            fairId: testFairId,
            bookId: book.id,
            type: StockMovementType.purchaseIn,
            quantity: 2,
          ),
        ),
      );

      // Sell 1 copy for ₹100
      const rcptId = 'rcpt_ref_target';
      await salesRepo.recordSale(
        receipt: SaleReceipt(
          id: rcptId,
          receiptNumber: 'RCPT-REF-1',
          fairId: testFairId,
          subtotalAmountPaise: 10000,
          discountAmountPaise: 0,
          totalAmountPaise: 10000,
          tenderedAmountPaise: 10000,
          changeAmountPaise: 0,
          refundedAmountPaise: 0,
          paymentStatus: 'paid',
          createdAt: DateTime.now(),
        ),
        items: [
          SaleItem(
            id: 'item_ref_target',
            receiptId: rcptId,
            bookId: book.id,
            bookTitle: book.title,
            quantity: 1, // Only 1 copy sold!
            unitMrpPaise: 10000,
            unitSellingPricePaise: 10000,
            itemDiscountPaise: 0,
            lineTotalPaise: 10000,
            unitCostPaise: 5000,
            lineCogsPaise: 5000,
            lineGrossProfitPaise: 5000,
            allocatedReceiptDiscountPaise: 0,
            condition: 'Brand New',
            createdAt: DateTime.now(),
          ),
        ],
        payments: [
          PaymentRecord(
            id: 'pay_ref_target',
            fairId: testFairId,
            amountPaise: 10000,
            paymentMethod: 'cash',
            paymentDate: DateTime.now(),
            accountId: 'acc_ref_cash',
            relatedEntityType: 'sale',
            relatedEntityId: rcptId,
            createdAt: DateTime.now(),
          ),
        ],
        clientRequestId: 'req_ref_sale',
      );

      // Two concurrent refund requests attempting to refund the 1 copy simultaneously
      final refundResults = await Future.wait([
        salesRepo
            .processSaleReturn(
              receiptId: rcptId,
              saleItemId: 'item_ref_target',
              returnQuantity: 1,
              condition: BookCondition.brandNew,
              isRestocked: true,
              refundAmountPaise: 10000,
              refundAccountId: 'acc_ref_cash',
              reason: 'Concurrent Return 1',
              clientRequestId: 'req_ref_attempt_1',
            )
            .then((_) => 'SUCCESS')
            .catchError((e) => 'FAILED: $e'),
        salesRepo
            .processSaleReturn(
              receiptId: rcptId,
              saleItemId: 'item_ref_target',
              returnQuantity: 1,
              condition: BookCondition.brandNew,
              isRestocked: true,
              refundAmountPaise: 10000,
              refundAccountId: 'acc_ref_cash',
              reason: 'Concurrent Return 2',
              clientRequestId: 'req_ref_attempt_2',
            )
            .then((_) => 'SUCCESS')
            .catchError((e) => 'FAILED: $e'),
      ]);

      // Exactly 1 refund must succeed, the other must be blocked by concurrency re-verification
      expect(refundResults.where((r) => r == 'SUCCESS').length, equals(1));
      expect(
        refundResults.where((r) => r.startsWith('FAILED')).length,
        equals(1),
      );

      // Receipt must be fully refunded (₹100), never over-refunded
      final finalReceipt = await salesRepo.getReceiptById(rcptId);
      expect(finalReceipt!.refundedAmountPaise, equals(10000));
      expect(finalReceipt.isFullyRefunded, isTrue);

      // Item returnedQuantity must be 1, never 2
      final finalItem = finalReceipt.items.first;
      expect(finalItem.returnedQuantity, equals(1));
    });
  });

  group('AUDIT B — Fair-Specific Inventory Isolation', () {
    test('selling 3 copies at Fair A leaves Fair B inventory completely unaffected', () async {
      await cashbookRepo.createAccount(
        CashbookAccount(
          id: 'acc_fairA_cash',
          fairId: testFairId,
          accountName: 'Fair A Cashbox',
          accountType: 'cash',
          openingBalancePaise: 100000,
          currentBalancePaise: 100000,
          isActive: true,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );

      // Shared book title registered in catalogue
      final bookX = createTestBook(
        id: 'book_X_shared',
        fairId: 'global',
        title: 'Book X Isolation Test',
        mrpPaise: 20000,
        defaultSellingPricePaise: 20000,
        estimatedCostPaise: 10000,
      );
      await db.books.put(bookX.id, BookModel.fromEntity(bookX));

      // Fair A: 10 copies allocated
      await db.stockMovements.put(
        'sm_fairA_init',
        StockMovementModel.fromEntity(
          createStockMovement(
            id: 'sm_fairA_init',
            fairId: testFairId,
            bookId: bookX.id,
            type: StockMovementType.purchaseIn,
            quantity: 10,
          ),
        ),
      );

      // Fair B: 5 copies allocated
      await db.stockMovements.put(
        'sm_fairB_init',
        StockMovementModel.fromEntity(
          createStockMovement(
            id: 'sm_fairB_init',
            fairId: testFairBId,
            bookId: bookX.id,
            type: StockMovementType.purchaseIn,
            quantity: 5,
          ),
        ),
      );

      // Verify initial isolated stock
      final stockAInitial = await inventoryRepo.getAvailableStockForBook(
        bookX.id,
        fairId: testFairId,
      );
      final stockBInitial = await inventoryRepo.getAvailableStockForBook(
        bookX.id,
        fairId: testFairBId,
      );
      expect(stockAInitial, equals(10));
      expect(stockBInitial, equals(5));

      // Sell 3 copies at Fair A
      await salesRepo.recordSale(
        receipt: SaleReceipt(
          id: 'rcpt_iso_A',
          receiptNumber: 'RCPT-ISO-A',
          fairId: testFairId,
          subtotalAmountPaise: 60000,
          discountAmountPaise: 0,
          totalAmountPaise: 60000,
          tenderedAmountPaise: 60000,
          changeAmountPaise: 0,
          refundedAmountPaise: 0,
          paymentStatus: 'paid',
          createdAt: DateTime.now(),
        ),
        items: [
          SaleItem(
            id: 'item_iso_A',
            receiptId: 'rcpt_iso_A',
            bookId: bookX.id,
            bookTitle: bookX.title,
            quantity: 3,
            unitMrpPaise: 20000,
            unitSellingPricePaise: 20000,
            itemDiscountPaise: 0,
            lineTotalPaise: 60000,
            unitCostPaise: 10000,
            lineCogsPaise: 30000,
            lineGrossProfitPaise: 30000,
            allocatedReceiptDiscountPaise: 0,
            condition: 'Brand New',
            createdAt: DateTime.now(),
          ),
        ],
        payments: [
          PaymentRecord(
            id: 'pay_iso_A',
            fairId: testFairId,
            amountPaise: 60000,
            paymentMethod: 'cash',
            paymentDate: DateTime.now(),
            accountId: 'acc_fairA_cash',
            relatedEntityType: 'sale',
            relatedEntityId: 'rcpt_iso_A',
            createdAt: DateTime.now(),
          ),
        ],
        clientRequestId: 'req_iso_sale',
      );

      // Fair A must have 7 copies remaining
      final stockAFinal = await inventoryRepo.getAvailableStockForBook(
        bookX.id,
        fairId: testFairId,
      );
      expect(stockAFinal, equals(7));

      // Fair B MUST STILL have 5 copies remaining
      final stockBFinal = await inventoryRepo.getAvailableStockForBook(
        bookX.id,
        fairId: testFairBId,
      );
      expect(stockBFinal, equals(5));
    });
  });

  group('AUDIT C & D — Returns, Restocking & COGS Reversal', () {
    test('Scenario 1 & 2: Restocked returns reverse COGS while damaged returns retain COGS as loss', () {
      const calculator = AccountingCalculator();

      // Receipt with 2 copies sold @ ₹300 each (unit cost ₹150)
      final returnEntryRestocked = {
        'returnId': 'ret_1',
        'saleItemId': 'si_restock',
        'returnQuantity': 1,
        'isRestocked': true, // Restocked -> COGS reversed
        'refundAmountPaise': 30000,
      };
      final returnEntryDamaged = {
        'returnId': 'ret_2',
        'saleItemId': 'si_damaged',
        'returnQuantity': 1,
        'isRestocked': false, // Damaged -> COGS NOT reversed
        'refundAmountPaise': 30000,
      };

      final receiptRestocked = SaleReceipt(
        id: 'r_restock',
        fairId: testFairId,
        receiptNumber: 'R-RESTOCK',
        subtotalAmountPaise: 60000,
        discountAmountPaise: 0,
        totalAmountPaise: 60000,
        refundedAmountPaise: 30000,
        paymentStatus: 'partially_refunded',
        returnsJson: jsonEncode([returnEntryRestocked]),
        createdAt: DateTime.now(),
        items: [
          SaleItem(
            id: 'si_restock',
            receiptId: 'r_restock',
            bookId: 'b_res_1',
            bookTitle: 'Restock Title',
            quantity: 2,
            unitMrpPaise: 30000,
            unitSellingPricePaise: 30000,
            lineTotalPaise: 60000,
            unitCostPaise: 15000,
            lineCogsPaise: 30000,
            lineGrossProfitPaise: 30000,
            returnedQuantity: 1,
            createdAt: DateTime.now(),
          ),
        ],
      );

      final receiptDamaged = SaleReceipt(
        id: 'r_damaged',
        fairId: testFairId,
        receiptNumber: 'R-DAMAGED',
        subtotalAmountPaise: 60000,
        discountAmountPaise: 0,
        totalAmountPaise: 60000,
        refundedAmountPaise: 30000,
        paymentStatus: 'partially_refunded',
        returnsJson: jsonEncode([returnEntryDamaged]),
        createdAt: DateTime.now(),
        items: [
          SaleItem(
            id: 'si_damaged',
            receiptId: 'r_damaged',
            bookId: 'b_dam_1',
            bookTitle: 'Damaged Title',
            quantity: 2,
            unitMrpPaise: 30000,
            unitSellingPricePaise: 30000,
            lineTotalPaise: 60000,
            unitCostPaise: 15000,
            lineCogsPaise: 30000,
            lineGrossProfitPaise: 30000,
            returnedQuantity: 1,
            createdAt: DateTime.now(),
          ),
        ],
      );

      // 1. Calculate metrics for restocked return
      final metricsRestocked = calculator.calculateMetrics(
        expenses: const [],
        accounts: const [],
        payments: const [],
        purchaseBatches: const [],
        investments: const [],
        receipts: [receiptRestocked],
      );

      // Sold COGS (₹300) - Reversed COGS for Restocked Return (₹150) = Net COGS ₹150 (15000 paise)
      expect(metricsRestocked.totalCogsPaise, equals(15000));
      // Net Revenue: ₹600 - ₹300 = ₹300
      expect(metricsRestocked.netSalesRevenuePaise, equals(30000));
      // Gross Profit: ₹300 - ₹150 = ₹150
      expect(metricsRestocked.grossProfitPaise, equals(15000));

      // 2. Calculate metrics for damaged return
      final metricsDamaged = calculator.calculateMetrics(
        expenses: const [],
        accounts: const [],
        payments: const [],
        purchaseBatches: const [],
        investments: const [],
        receipts: [receiptDamaged],
      );

      // Damaged return DOES NOT reverse COGS: Net COGS remains ₹300 (30000 paise)
      expect(metricsDamaged.totalCogsPaise, equals(30000));
      // Net Revenue: ₹600 - ₹300 = ₹300
      expect(metricsDamaged.netSalesRevenuePaise, equals(30000));
      // Gross Profit: ₹300 Net Revenue - ₹300 COGS = ₹0 (business absorbed the lost book cost)
      expect(metricsDamaged.grossProfitPaise, equals(0));
    });

    test('Provisional Accounting: unverified costs are tracked and excluded from finalized realized net profit', () {
      const calculator = AccountingCalculator();

      final List<SaleReceipt> receipts = [
        // Verified sale: revenue ₹400, COGS ₹200 -> profit ₹200
        SaleReceipt(
          id: 'rcpt_ver',
          fairId: testFairId,
          receiptNumber: 'R-VER',
          subtotalAmountPaise: 40000,
          discountAmountPaise: 0,
          totalAmountPaise: 40000,
          createdAt: DateTime.now(),
          items: [
            SaleItem(
              id: 'si_ver',
              receiptId: 'rcpt_ver',
              bookId: 'b_ver',
              bookTitle: 'Verified Title',
              quantity: 1,
              unitMrpPaise: 40000,
              unitSellingPricePaise: 40000,
              lineTotalPaise: 40000,
              unitCostPaise: 20000,
              lineCogsPaise: 20000,
              lineGrossProfitPaise: 20000,
              isCostProvisional: false,
              createdAt: DateTime.now(),
            ),
          ],
        ),
        // Provisional sale: revenue ₹300, unknown COGS ₹0 -> flagged provisional
        SaleReceipt(
          id: 'rcpt_prov',
          fairId: testFairId,
          receiptNumber: 'R-PROV',
          subtotalAmountPaise: 30000,
          discountAmountPaise: 0,
          totalAmountPaise: 30000,
          createdAt: DateTime.now(),
          items: [
            SaleItem(
              id: 'si_prov',
              receiptId: 'rcpt_prov',
              bookId: 'b_prov',
              bookTitle: 'Unverified Cost Title',
              quantity: 1,
              unitMrpPaise: 30000,
              unitSellingPricePaise: 30000,
              lineTotalPaise: 30000,
              unitCostPaise: 0,
              lineCogsPaise: 0,
              lineGrossProfitPaise: 30000,
              isCostProvisional: true,
              createdAt: DateTime.now(),
            ),
          ],
        ),
      ];

      // Operating expenses: ₹50
      final List<Expense> expenses = [
        Expense(
          id: 'exp_1',
          fairId: testFairId,
          categoryId: 'cat_rent',
          title: 'Stall Expenses',
          amountPaise: 5000,
          outstandingAmountPaise: 5000,
          expenseDate: DateTime.now(),
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      ];

      final metrics = calculator.calculateMetrics(
        expenses: expenses,
        accounts: const [],
        payments: const [],
        purchaseBatches: const [],
        investments: const [],
        receipts: receipts,
      );

      expect(metrics.hasProvisionalCosts, isTrue);
      expect(metrics.provisionalSalesRevenuePaise, equals(30000));
      expect(metrics.verifiedSalesRevenuePaise, equals(40000));

      // Realized Gross Profit is strictly from verified sales: ₹400 - ₹200 = ₹200 (20000 paise)
      expect(metrics.realizedGrossProfitPaise, equals(20000));

      // Realized Net Profit: ₹200 Realized Gross - ₹50 Expenses = ₹150 (15000 paise)
      expect(metrics.realizedNetProfitPaise, equals(15000));

      // Overall Net Profit includes provisional amounts with clear indicator: ₹200 + ₹300 - ₹50 = ₹450
      expect(metrics.netProfitPaise, equals(45000));
    });
  });

  group('AUDIT E — Financial Recovery Engine Dual Corroboration', () {
    test('Startup recovery corroborates complete on-disk sales settlement and safely rolls forward to committed', () async {
      await cashbookRepo.createAccount(
        CashbookAccount(
          id: 'acc_recov_cash',
          fairId: testFairId,
          accountName: 'Recov Cash',
          accountType: 'cash',
          openingBalancePaise: 100000,
          currentBalancePaise: 100000,
          isActive: true,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );

      const receiptId = 'rcpt_recov_complete';
      final receipt = SaleReceipt(
        id: receiptId,
        receiptNumber: 'RCPT-RCV-01',
        fairId: testFairId,
        subtotalAmountPaise: 25000,
        discountAmountPaise: 0,
        totalAmountPaise: 25000,
        paymentStatus: 'paid',
        createdAt: DateTime.now(),
      );
      await db.salesReceipts.put(
        receiptId,
        SaleReceiptModel.fromEntity(receipt),
      );

      final item = SaleItem(
        id: 'item_rcv_1',
        receiptId: receiptId,
        bookId: 'b_rcv_1',
        bookTitle: 'Recovery Book',
        quantity: 1,
        unitMrpPaise: 25000,
        unitSellingPricePaise: 25000,
        lineTotalPaise: 25000,
        unitCostPaise: 12000,
        lineCogsPaise: 12000,
        lineGrossProfitPaise: 13000,
        createdAt: DateTime.now(),
      );
      await db.saleItems.put(item.id, SaleItemModel.fromEntity(item));

      final sm = createStockMovement(
        id: 'sm_rcv_1',
        fairId: testFairId,
        bookId: 'b_rcv_1',
        type: StockMovementType.saleOut,
        quantity: 1,
        refId: receiptId,
      );
      await db.stockMovements.put(sm.id, StockMovementModel.fromEntity(sm));

      final pay = PaymentRecord(
        id: 'pay_rcv_1',
        fairId: testFairId,
        amountPaise: 25000,
        paymentMethod: 'cash',
        paymentDate: DateTime.now(),
        accountId: 'acc_recov_cash',
        relatedEntityType: 'sale',
        relatedEntityId: receiptId,
        createdAt: DateTime.now(),
      );
      await db.paymentRecords.put(pay.id, PaymentRecordModel.fromEntity(pay));

      final tx = AccountTransaction(
        id: 'tx_rcv_1',
        fairId: testFairId,
        accountId: 'acc_recov_cash',
        transactionType: 'sale_receipt',
        direction: 'inflow',
        amountPaise: 25000,
        transactionDate: DateTime.now(),
        referenceType: 'sale_receipt',
        referenceId: receiptId,
        description: 'Sale Receipt #RCPT-RCV-01',
        createdAt: DateTime.now(),
      );
      await db.accountTransactions.put(
        tx.id,
        AccountTransactionModel.fromEntity(tx),
      );

      // Prepared journal entry simulating power loss right before WAL commit
      final op = FinancialOperationModel(
        id: 'op_rcv_complete',
        fairId: testFairId,
        idempotencyKey: 'sale_${testFairId}_req_rcv_complete',
        requestFingerprint: 'dummy_fp',
        operationType: 'sales_settlement',
        status: 'prepared',
        amountPaise: 25000,
        primaryEntityId: receiptId,
        payloadJson: jsonEncode({
          'receiptId': receiptId,
          'saleItemIds': [item.id],
          'accountIds': ['acc_recov_cash'],
        }),
        createdAtEpoch: DateTime.now().millisecondsSinceEpoch,
        updatedAtEpoch: DateTime.now().millisecondsSinceEpoch,
      );
      await journalDs.saveOperation(op);

      // Run recovery
      final recovered = await recoveryEngine.runStartupRecovery();
      expect(recovered, equals(1));

      // Verified: status is rolled forward to committed
      final finalOp = journalDs.getOperationById(op.id);
      expect(finalOp!.status, equals('committed'));

      // Account balance reprojected: ₹1,000 + ₹250 = ₹1,250
      final acc = await cashbookRepo.getAccountById('acc_recov_cash');
      expect(acc!.currentBalancePaise, equals(125000));
    });
  });
}
