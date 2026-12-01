import 'dart:convert';

import '../../../book_fairs/domain/entities/book_fair.dart';
import '../../../book_fairs/domain/entities/investment.dart' as inv;
import '../../../book_fairs/domain/entities/partner.dart';
import '../../../cashbook/domain/entities/account_transaction.dart';
import '../../../cashbook/domain/entities/cashbook_account.dart';
import '../../../expenses/domain/entities/expense.dart';
import '../../../expenses/domain/entities/expense_category.dart';
import '../../../inventory/domain/entities/book.dart';
import '../../../inventory/domain/entities/purchase_batch.dart';
import '../../../inventory/domain/entities/purchase_item.dart';
import '../../../inventory/domain/entities/stock_movement.dart';
import '../../../inventory/domain/entities/supplier.dart';
import '../../../payments/domain/entities/payment_record.dart';
import '../../../sales/domain/entities/sale_item.dart';
import '../../../sales/domain/entities/sale_receipt.dart';
import '../../../settlement/domain/entities/daily_cash_reconciliation.dart';
import '../../../settlement/domain/entities/fair_closing_snapshot.dart';
import '../../../settlement/domain/entities/inventory_transfer.dart';
import '../../../settlement/domain/entities/partner_loan.dart';
import '../../../settlement/domain/entities/partner_settlement.dart';
import '../../../settlement/domain/entities/profit_sharing_agreement.dart';
import '../../../settlement/domain/entities/provisional_cost_resolution.dart';

/// Centralized serializer and deserializer for all BookFair Manager business entities.
/// Produces standardized JSON maps suitable for cross-device `.bfmshare` data exchange.
class EntityJsonSerializer {
  const EntityJsonSerializer();

  // --- BookFair ---
  Map<String, dynamic> serializeBookFair(BookFair entity) => {
    'id': entity.id,
    'name': entity.name,
    'location': entity.location,
    'city': entity.city,
    'state': entity.state,
    'startDate': entity.startDate.toIso8601String(),
    'endDate': entity.endDate.toIso8601String(),
    'setupDate': entity.setupDate?.toIso8601String(),
    'closingDate': entity.closingDate?.toIso8601String(),
    'estimatedBudgetPaise': entity.estimatedBudgetPaise,
    'initialInvestmentPaise': entity.initialInvestmentPaise,
    'currency': entity.currency,
    'partnerCount': entity.partnerCount,
    'partnershipType': entity.partnershipType,
    'initialPartnerSetup': entity.initialPartnerSetup,
    'description': entity.description,
    'operationalNotes': entity.operationalNotes,
    'isDraft': entity.isDraft,
    'isArchived': entity.isArchived,
    'createdAt': entity.createdAt.toIso8601String(),
    'updatedAt': entity.updatedAt.toIso8601String(),
  };

  BookFair deserializeBookFair(Map<String, dynamic> json) => BookFair(
    id: json['id'] as String,
    name: json['name'] as String,
    location: json['location'] as String? ?? '',
    city: json['city'] as String? ?? '',
    state: json['state'] as String? ?? '',
    startDate: DateTime.parse(json['startDate'] as String),
    endDate: DateTime.parse(json['endDate'] as String),
    setupDate: json['setupDate'] != null ? DateTime.parse(json['setupDate'] as String) : null,
    closingDate: json['closingDate'] != null ? DateTime.parse(json['closingDate'] as String) : null,
    estimatedBudgetPaise: json['estimatedBudgetPaise'] as int? ?? 0,
    initialInvestmentPaise: json['initialInvestmentPaise'] as int? ?? 0,
    currency: json['currency'] as String? ?? 'INR',
    partnerCount: json['partnerCount'] as int? ?? 1,
    partnershipType: json['partnershipType'] as String? ?? 'Sole Proprietorship',
    initialPartnerSetup: json['initialPartnerSetup'] as String? ?? '',
    description: json['description'] as String? ?? '',
    operationalNotes: json['operationalNotes'] as String? ?? '',
    isDraft: json['isDraft'] as bool? ?? false,
    isArchived: json['isArchived'] as bool? ?? false,
    createdAt: DateTime.parse(json['createdAt'] as String),
    updatedAt: DateTime.parse(json['updatedAt'] as String),
  );

  // --- Partner ---
  Map<String, dynamic> serializePartner(Partner entity) => {
    'id': entity.id,
    'fairId': entity.fairId,
    'fullName': entity.fullName,
    'phoneNumber': entity.phoneNumber,
    'email': entity.email,
    'role': entity.role.name,
    'joinedAt': entity.joinedAt.toIso8601String(),
    'profitSharingPercentage': entity.profitSharingPercentage,
    'notes': entity.notes,
    'isActive': entity.isActive,
    'createdAt': entity.createdAt.toIso8601String(),
    'updatedAt': entity.updatedAt.toIso8601String(),
  };

  Partner deserializePartner(Map<String, dynamic> json) => Partner(
    id: json['id'] as String,
    fairId: json['fairId'] as String,
    fullName: json['fullName'] as String? ?? json['name'] as String? ?? '',
    phoneNumber: json['phoneNumber'] as String?,
    email: json['email'] as String?,
    role: PartnerRole.fromString(json['role'] as String?),
    joinedAt: json['joinedAt'] != null
        ? DateTime.parse(json['joinedAt'] as String)
        : DateTime.parse(json['createdAt'] as String),
    profitSharingPercentage: (json['profitSharingPercentage'] as num?)?.toDouble(),
    notes: json['notes'] as String? ?? '',
    isActive: json['isActive'] as bool? ?? true,
    createdAt: DateTime.parse(json['createdAt'] as String),
    updatedAt: DateTime.parse(json['updatedAt'] as String),
  );

  // --- Investment ---
  Map<String, dynamic> serializeInvestment(inv.Investment entity) => {
    'id': entity.id,
    'fairId': entity.fairId,
    'partnerId': entity.partnerId,
    'amountPaise': entity.amountPaise,
    'contributionType': entity.contributionType.name,
    'paymentMethod': entity.paymentMethod.name,
    'contributionDate': entity.contributionDate.toIso8601String(),
    'referenceNumber': entity.referenceNumber,
    'notes': entity.notes,
    'createdAt': entity.createdAt.toIso8601String(),
    'updatedAt': entity.updatedAt.toIso8601String(),
  };

  inv.Investment deserializeInvestment(Map<String, dynamic> json) => inv.Investment(
    id: json['id'] as String,
    fairId: json['fairId'] as String,
    partnerId: json['partnerId'] as String,
    amountPaise: json['amountPaise'] as int,
    contributionType: inv.ContributionType.fromString(json['contributionType'] as String?),
    paymentMethod: inv.PaymentMethod.fromString(json['paymentMethod'] as String?),
    contributionDate: DateTime.parse(json['contributionDate'] as String),
    referenceNumber: json['referenceNumber'] as String?,
    notes: json['notes'] as String? ?? '',
    createdAt: DateTime.parse(json['createdAt'] as String),
    updatedAt: DateTime.parse(json['updatedAt'] as String),
  );

  // --- Book ---
  Map<String, dynamic> serializeBook(Book entity) => {
    'id': entity.id,
    'fairId': entity.fairId,
    'title': entity.title,
    'subtitle': entity.subtitle,
    'author': entity.author,
    'additionalAuthors': entity.additionalAuthors,
    'publisher': entity.publisher,
    'isbn10': entity.isbn10,
    'isbn13': entity.isbn13,
    'genre': entity.genre,
    'language': entity.language,
    'description': entity.description,
    'coverImagePath': entity.coverImagePath,
    'coverImageSource': entity.coverImageSource,
    'mrpPaise': entity.mrpPaise,
    'defaultSellingPricePaise': entity.defaultSellingPricePaise,
    'condition': entity.condition.name,
    'conditionNotes': entity.conditionNotes,
    'isPreviousStock': entity.isPreviousStock,
    'openingStockQuantity': entity.openingStockQuantity,
    'estimatedCostPaise': entity.estimatedCostPaise,
    'isActive': entity.isActive,
    'createdAt': entity.createdAt.toIso8601String(),
    'updatedAt': entity.updatedAt.toIso8601String(),
  };

  Book deserializeBook(Map<String, dynamic> json) => Book(
    id: json['id'] as String,
    fairId: json['fairId'] as String? ?? 'global',
    title: json['title'] as String,
    subtitle: json['subtitle'] as String?,
    author: json['author'] as String? ?? '',
    additionalAuthors: List<String>.from(json['additionalAuthors'] as List? ?? []),
    publisher: json['publisher'] as String? ?? '',
    isbn10: json['isbn10'] as String?,
    isbn13: json['isbn13'] as String?,
    genre: json['genre'] as String? ?? 'General',
    language: json['language'] as String? ?? 'English',
    description: json['description'] as String? ?? '',
    coverImagePath: json['coverImagePath'] as String?,
    coverImageSource: json['coverImageSource'] as String?,
    mrpPaise: json['mrpPaise'] as int? ?? 0,
    defaultSellingPricePaise: json['defaultSellingPricePaise'] as int? ?? 0,
    condition: BookCondition.fromString(json['condition'] as String?),
    conditionNotes: json['conditionNotes'] as String? ?? '',
    isPreviousStock: json['isPreviousStock'] as bool? ?? false,
    openingStockQuantity: json['openingStockQuantity'] as int? ?? 0,
    estimatedCostPaise: json['estimatedCostPaise'] as int? ?? 0,
    isActive: json['isActive'] as bool? ?? true,
    createdAt: DateTime.parse(json['createdAt'] as String),
    updatedAt: DateTime.parse(json['updatedAt'] as String),
  );

  // --- Supplier ---
  Map<String, dynamic> serializeSupplier(Supplier entity) => {
    'id': entity.id,
    'name': entity.name,
    'contactNumber': entity.contactNumber,
    'email': entity.email,
    'address': entity.address,
    'notes': entity.notes,
    'createdAt': entity.createdAt.toIso8601String(),
    'updatedAt': entity.updatedAt.toIso8601String(),
  };

  Supplier deserializeSupplier(Map<String, dynamic> json) => Supplier(
    id: json['id'] as String,
    name: json['name'] as String,
    contactNumber: json['contactNumber'] as String? ?? '',
    email: json['email'] as String? ?? '',
    address: json['address'] as String? ?? '',
    notes: json['notes'] as String? ?? '',
    createdAt: DateTime.parse(json['createdAt'] as String),
    updatedAt: DateTime.parse(json['updatedAt'] as String),
  );

  // --- PurchaseBatch ---
  Map<String, dynamic> serializePurchaseBatch(PurchaseBatch entity) => {
    'id': entity.id,
    'fairId': entity.fairId,
    'supplierId': entity.supplierId,
    'purchaseDate': entity.purchaseDate.toIso8601String(),
    'invoiceNumber': entity.invoiceNumber,
    'purchaseReference': entity.purchaseReference,
    'totalQuantity': entity.totalQuantity,
    'totalBookCostPaise': entity.totalBookCostPaise,
    'additionalChargesPaise': entity.additionalChargesPaise,
    'totalAcquisitionCostPaise': entity.totalAcquisitionCostPaise,
    'paymentStatus': entity.paymentStatus,
    'paymentMethod': entity.paymentMethod,
    'notes': entity.notes,
    'createdAt': entity.createdAt.toIso8601String(),
  };

  PurchaseBatch deserializePurchaseBatch(Map<String, dynamic> json) => PurchaseBatch(
    id: json['id'] as String,
    fairId: json['fairId'] as String,
    supplierId: json['supplierId'] as String?,
    purchaseDate: DateTime.parse(json['purchaseDate'] as String),
    invoiceNumber: json['invoiceNumber'] as String?,
    purchaseReference: json['purchaseReference'] as String?,
    totalQuantity: json['totalQuantity'] as int? ?? 0,
    totalBookCostPaise: json['totalBookCostPaise'] as int? ?? 0,
    additionalChargesPaise: json['additionalChargesPaise'] as int? ?? 0,
    totalAcquisitionCostPaise: json['totalAcquisitionCostPaise'] as int? ?? 0,
    paymentStatus: json['paymentStatus'] as String? ?? 'Paid',
    paymentMethod: json['paymentMethod'] as String? ?? 'Bank Transfer',
    notes: json['notes'] as String? ?? '',
    createdAt: DateTime.parse(json['createdAt'] as String),
  );

  // --- PurchaseItem ---
  Map<String, dynamic> serializePurchaseItem(PurchaseItem entity) => {
    'id': entity.id,
    'batchId': entity.batchId,
    'bookId': entity.bookId,
    'quantity': entity.quantity,
    'unitPurchaseCostPaise': entity.unitPurchaseCostPaise,
    'lineTotalPaise': entity.lineTotalPaise,
    'condition': entity.condition.name,
    'notes': entity.notes,
  };

  PurchaseItem deserializePurchaseItem(Map<String, dynamic> json) => PurchaseItem(
    id: json['id'] as String,
    batchId: json['batchId'] as String,
    bookId: json['bookId'] as String,
    quantity: json['quantity'] as int? ?? 0,
    unitPurchaseCostPaise: json['unitPurchaseCostPaise'] as int? ?? 0,
    lineTotalPaise: json['lineTotalPaise'] as int? ?? 0,
    condition: BookCondition.fromString(json['condition'] as String?),
    notes: json['notes'] as String? ?? '',
  );

  // --- StockMovement ---
  Map<String, dynamic> serializeStockMovement(StockMovement entity) => {
    'id': entity.id,
    'fairId': entity.fairId,
    'bookId': entity.bookId,
    'quantity': entity.quantity,
    'movementType': entity.movementType.name,
    'referenceId': entity.referenceId,
    'movementDate': entity.movementDate.toIso8601String(),
    'notes': entity.notes,
    'createdAt': entity.createdAt.toIso8601String(),
  };

  StockMovement deserializeStockMovement(Map<String, dynamic> json) => StockMovement(
    id: json['id'] as String,
    fairId: json['fairId'] as String? ?? 'legacy_unallocated',
    bookId: json['bookId'] as String,
    quantity: json['quantity'] as int,
    movementType: StockMovementType.fromString(json['movementType'] as String?),
    referenceId: json['referenceId'] as String?,
    movementDate: DateTime.parse(json['movementDate'] as String),
    notes: json['notes'] as String? ?? '',
    createdAt: DateTime.parse(json['createdAt'] as String),
  );

  // --- ExpenseCategory ---
  Map<String, dynamic> serializeExpenseCategory(ExpenseCategory entity) => {
    'id': entity.id,
    'name': entity.name,
    'iconName': entity.iconName,
    'isCustom': entity.isCustom,
    'isSystem': entity.isSystem,
    'createdAt': entity.createdAt.toIso8601String(),
  };

  ExpenseCategory deserializeExpenseCategory(Map<String, dynamic> json) => ExpenseCategory(
    id: json['id'] as String,
    name: json['name'] as String,
    iconName: json['iconName'] as String?,
    isCustom: json['isCustom'] as bool? ?? false,
    isSystem: json['isSystem'] as bool? ?? true,
    createdAt: DateTime.parse(json['createdAt'] as String),
  );

  // --- Expense ---
  Map<String, dynamic> serializeExpense(Expense entity) => {
    'id': entity.id,
    'fairId': entity.fairId,
    'categoryId': entity.categoryId,
    'title': entity.title,
    'amountPaise': entity.amountPaise,
    'paidAmountPaise': entity.paidAmountPaise,
    'outstandingAmountPaise': entity.outstandingAmountPaise,
    'paymentStatus': entity.paymentStatus,
    'paymentMethod': entity.paymentMethod,
    'paidByPartnerId': entity.paidByPartnerId,
    'expenseDate': entity.expenseDate.toIso8601String(),
    'notes': entity.notes,
    'receiptImagePath': entity.receiptImagePath,
    'createdAt': entity.createdAt.toIso8601String(),
    'updatedAt': entity.updatedAt.toIso8601String(),
  };

  Expense deserializeExpense(Map<String, dynamic> json) => Expense(
    id: json['id'] as String,
    fairId: json['fairId'] as String,
    categoryId: json['categoryId'] as String,
    title: json['title'] as String,
    amountPaise: json['amountPaise'] as int,
    paidAmountPaise: json['paidAmountPaise'] as int? ?? 0,
    outstandingAmountPaise: json['outstandingAmountPaise'] as int? ?? 0,
    paymentStatus: json['paymentStatus'] as String? ?? 'paid',
    paymentMethod: json['paymentMethod'] as String? ?? 'cash',
    paidByPartnerId: json['paidByPartnerId'] as String?,
    expenseDate: DateTime.parse(json['expenseDate'] as String),
    notes: json['notes'] as String? ?? '',
    receiptImagePath: json['receiptImagePath'] as String?,
    createdAt: DateTime.parse(json['createdAt'] as String),
    updatedAt: DateTime.parse(json['updatedAt'] as String),
  );

  // --- CashbookAccount ---
  Map<String, dynamic> serializeCashbookAccount(CashbookAccount entity) => {
    'id': entity.id,
    'fairId': entity.fairId,
    'accountName': entity.accountName,
    'accountType': entity.accountType,
    'openingBalancePaise': entity.openingBalancePaise,
    'currentBalancePaise': entity.currentBalancePaise,
    'isActive': entity.isActive,
    'createdAt': entity.createdAt.toIso8601String(),
    'updatedAt': entity.updatedAt.toIso8601String(),
  };

  CashbookAccount deserializeCashbookAccount(Map<String, dynamic> json) => CashbookAccount(
    id: json['id'] as String,
    fairId: json['fairId'] as String,
    accountName: json['accountName'] as String,
    accountType: json['accountType'] as String? ?? 'cash',
    openingBalancePaise: json['openingBalancePaise'] as int? ?? 0,
    currentBalancePaise: json['currentBalancePaise'] as int? ?? 0,
    isActive: json['isActive'] as bool? ?? true,
    createdAt: DateTime.parse(json['createdAt'] as String),
    updatedAt: DateTime.parse(json['updatedAt'] as String),
  );

  // --- AccountTransaction ---
  Map<String, dynamic> serializeAccountTransaction(AccountTransaction entity) => {
    'id': entity.id,
    'fairId': entity.fairId,
    'accountId': entity.accountId,
    'transactionType': entity.transactionType,
    'direction': entity.direction,
    'amountPaise': entity.amountPaise,
    'transactionDate': entity.transactionDate.toIso8601String(),
    'referenceType': entity.referenceType,
    'referenceId': entity.referenceId,
    'description': entity.description,
    'createdAt': entity.createdAt.toIso8601String(),
  };

  AccountTransaction deserializeAccountTransaction(Map<String, dynamic> json) => AccountTransaction(
    id: json['id'] as String,
    fairId: json['fairId'] as String,
    accountId: json['accountId'] as String,
    transactionType: json['transactionType'] as String,
    direction: json['direction'] as String,
    amountPaise: json['amountPaise'] as int,
    transactionDate: DateTime.parse(json['transactionDate'] as String),
    referenceType: json['referenceType'] as String? ?? 'manual',
    referenceId: json['referenceId'] as String?,
    description: json['description'] as String? ?? '',
    createdAt: DateTime.parse(json['createdAt'] as String),
  );

  // --- PaymentRecord ---
  Map<String, dynamic> serializePaymentRecord(PaymentRecord entity) => entity.toMap();

  PaymentRecord deserializePaymentRecord(Map<String, dynamic> json) => PaymentRecord(
    id: json['id'] as String,
    fairId: json['fairId'] as String,
    amountPaise: json['amountPaise'] as int,
    paymentMethod: json['paymentMethod'] as String? ?? 'cash',
    paymentDate: DateTime.parse(json['paymentDate'] as String),
    accountId: json['accountId'] as String?,
    payerPartnerId: json['payerPartnerId'] as String?,
    recipientPartnerId: json['recipientPartnerId'] as String?,
    supplierId: json['supplierId'] as String?,
    referenceNumber: json['referenceNumber'] as String?,
    relatedEntityType: json['relatedEntityType'] as String? ?? 'expense',
    relatedEntityId: json['relatedEntityId'] as String? ?? '',
    notes: json['notes'] as String? ?? '',
    createdAt: DateTime.parse(json['createdAt'] as String),
  );

  // --- SaleReceipt ---
  Map<String, dynamic> serializeSaleReceipt(SaleReceipt entity) => {
    'id': entity.id,
    'receiptNumber': entity.receiptNumber,
    'fairId': entity.fairId,
    'cashierId': entity.cashierId,
    'cashierName': entity.cashierName,
    'subtotalAmountPaise': entity.subtotalAmountPaise,
    'discountAmountPaise': entity.discountAmountPaise,
    'totalAmountPaise': entity.totalAmountPaise,
    'tenderedAmountPaise': entity.tenderedAmountPaise,
    'changeAmountPaise': entity.changeAmountPaise,
    'paymentStatus': entity.paymentStatus,
    'refundedAmountPaise': entity.refundedAmountPaise,
    'customerName': entity.customerName,
    'customerPhone': entity.customerPhone,
    'notes': entity.notes,
    'isUnverifiedStockSale': entity.isUnverifiedStockSale,
    'isCostProvisional': entity.isCostProvisional,
    'returnsJson': entity.returnsJson,
    'createdAt': entity.createdAt.toIso8601String(),
  };

  SaleReceipt deserializeSaleReceipt(Map<String, dynamic> json) => SaleReceipt(
    id: json['id'] as String,
    receiptNumber: json['receiptNumber'] as String,
    fairId: json['fairId'] as String,
    cashierId: json['cashierId'] as String?,
    cashierName: json['cashierName'] as String? ?? 'Stall Volunteer',
    subtotalAmountPaise: json['subtotalAmountPaise'] as int? ?? 0,
    discountAmountPaise: json['discountAmountPaise'] as int? ?? 0,
    totalAmountPaise: json['totalAmountPaise'] as int? ?? 0,
    tenderedAmountPaise: json['tenderedAmountPaise'] as int?,
    changeAmountPaise: json['changeAmountPaise'] as int?,
    paymentStatus: json['paymentStatus'] as String? ?? 'paid',
    refundedAmountPaise: json['refundedAmountPaise'] as int? ?? 0,
    customerName: json['customerName'] as String?,
    customerPhone: json['customerPhone'] as String?,
    notes: json['notes'] as String? ?? '',
    isUnverifiedStockSale: json['isUnverifiedStockSale'] as bool? ?? false,
    isCostProvisional: json['isCostProvisional'] as bool? ?? false,
    returnsJson: json['returnsJson'] as String? ?? '[]',
    createdAt: DateTime.parse(json['createdAt'] as String),
  );

  // --- SaleItem ---
  Map<String, dynamic> serializeSaleItem(SaleItem entity) => {
    'id': entity.id,
    'receiptId': entity.receiptId,
    'bookId': entity.bookId,
    'bookTitle': entity.bookTitle,
    'bookAuthor': entity.bookAuthor,
    'isbn': entity.isbn,
    'condition': entity.condition,
    'quantity': entity.quantity,
    'unitMrpPaise': entity.unitMrpPaise,
    'unitSellingPricePaise': entity.unitSellingPricePaise,
    'itemDiscountPaise': entity.itemDiscountPaise,
    'allocatedReceiptDiscountPaise': entity.allocatedReceiptDiscountPaise,
    'lineTotalPaise': entity.lineTotalPaise,
    'unitCostPaise': entity.unitCostPaise,
    'lineCogsPaise': entity.lineCogsPaise,
    'lineGrossProfitPaise': entity.lineGrossProfitPaise,
    'isUnverifiedStock': entity.isUnverifiedStock,
    'isCostProvisional': entity.isCostProvisional,
    'overrideAuthorizerId': entity.overrideAuthorizerId,
    'overrideReason': entity.overrideReason,
    'returnedQuantity': entity.returnedQuantity,
    'createdAt': entity.createdAt.toIso8601String(),
  };

  SaleItem deserializeSaleItem(Map<String, dynamic> json) => SaleItem(
    id: json['id'] as String,
    receiptId: json['receiptId'] as String,
    bookId: json['bookId'] as String,
    bookTitle: json['bookTitle'] as String,
    bookAuthor: json['bookAuthor'] as String? ?? '',
    isbn: json['isbn'] as String?,
    condition: json['condition'] as String? ?? 'Brand New',
    quantity: json['quantity'] as int? ?? 1,
    unitMrpPaise: json['unitMrpPaise'] as int? ?? 0,
    unitSellingPricePaise: json['unitSellingPricePaise'] as int? ?? 0,
    itemDiscountPaise: json['itemDiscountPaise'] as int? ?? 0,
    allocatedReceiptDiscountPaise: json['allocatedReceiptDiscountPaise'] as int? ?? 0,
    lineTotalPaise: json['lineTotalPaise'] as int? ?? 0,
    unitCostPaise: json['unitCostPaise'] as int? ?? 0,
    lineCogsPaise: json['lineCogsPaise'] as int? ?? 0,
    lineGrossProfitPaise: json['lineGrossProfitPaise'] as int? ?? 0,
    isUnverifiedStock: json['isUnverifiedStock'] as bool? ?? false,
    isCostProvisional: json['isCostProvisional'] as bool? ?? false,
    overrideAuthorizerId: json['overrideAuthorizerId'] as String?,
    overrideReason: json['overrideReason'] as String?,
    returnedQuantity: json['returnedQuantity'] as int? ?? 0,
    createdAt: DateTime.parse(json['createdAt'] as String),
  );

  // --- DailyCashReconciliation ---
  Map<String, dynamic> serializeDailyCashReconciliation(DailyCashReconciliation entity) => {
    'id': entity.id,
    'fairId': entity.fairId,
    'reconciliationDate': entity.reconciliationDate.toIso8601String(),
    'openingFloatPaise': entity.openingFloatPaise,
    'cashSalesPaise': entity.cashSalesPaise,
    'cashRefundsPaise': entity.cashRefundsPaise,
    'cashExpensesPaise': entity.cashExpensesPaise,
    'cashPartnerContributionsPaise': entity.cashPartnerContributionsPaise,
    'cashWithdrawalsPaise': entity.cashWithdrawalsPaise,
    'actualPhysicalCashPaise': entity.actualPhysicalCashPaise,
    'upiSalesPaise': entity.upiSalesPaise,
    'upiSettledPaise': entity.upiSettledPaise,
    'reconciledByUserId': entity.reconciledByUserId,
    'notes': entity.notes,
    'createdAt': entity.createdAt.toIso8601String(),
    'updatedAt': entity.updatedAt.toIso8601String(),
  };

  DailyCashReconciliation deserializeDailyCashReconciliation(Map<String, dynamic> json) =>
      DailyCashReconciliation(
        id: json['id'] as String,
        fairId: json['fairId'] as String,
        reconciliationDate: DateTime.parse(json['reconciliationDate'] as String),
        openingFloatPaise: json['openingFloatPaise'] as int? ?? 0,
        cashSalesPaise: json['cashSalesPaise'] as int? ?? 0,
        cashRefundsPaise: json['cashRefundsPaise'] as int? ?? 0,
        cashExpensesPaise: json['cashExpensesPaise'] as int? ?? 0,
        cashPartnerContributionsPaise: json['cashPartnerContributionsPaise'] as int? ?? 0,
        cashWithdrawalsPaise: json['cashWithdrawalsPaise'] as int? ?? 0,
        actualPhysicalCashPaise: json['actualPhysicalCashPaise'] as int? ?? 0,
        upiSalesPaise: json['upiSalesPaise'] as int? ?? 0,
        upiSettledPaise: json['upiSettledPaise'] as int? ?? 0,
        reconciledByUserId: json['reconciledByUserId'] as String? ?? '',
        notes: json['notes'] as String? ?? '',
        createdAt: DateTime.parse(json['createdAt'] as String),
        updatedAt: DateTime.parse(json['updatedAt'] as String),
      );

  // --- ProfitSharingAgreement ---
  Map<String, dynamic> serializeProfitSharingAgreement(ProfitSharingAgreement entity) => {
    'id': entity.id,
    'fairId': entity.fairId,
    'method': entity.method.name,
    'partnerShares': entity.partnerShares,
    'partnerWeights': entity.partnerWeights,
    'effectiveDate': entity.effectiveDate.toIso8601String(),
    'approvedByPartnerIds': entity.approvedByPartnerIds,
    'isFinalized': entity.isFinalized,
    'notes': entity.notes,
    'version': entity.version,
    'createdAt': entity.createdAt.toIso8601String(),
    'updatedAt': entity.updatedAt.toIso8601String(),
  };

  ProfitSharingAgreement deserializeProfitSharingAgreement(Map<String, dynamic> json) =>
      ProfitSharingAgreement(
        id: json['id'] as String,
        fairId: json['fairId'] as String,
        method: ProfitSharingMethod.fromString(json['method'] as String?),
        partnerShares: Map<String, double>.from(
          (json['partnerShares'] as Map? ?? {}).map(
            (k, v) => MapEntry(k.toString(), (v as num).toDouble()),
          ),
        ),
        partnerWeights: Map<String, int>.from(
          (json['partnerWeights'] as Map? ?? {}).map(
            (k, v) => MapEntry(k.toString(), (v as num).toInt()),
          ),
        ),
        effectiveDate: DateTime.parse(json['effectiveDate'] as String),
        approvedByPartnerIds: List<String>.from(json['approvedByPartnerIds'] as List? ?? []),
        isFinalized: json['isFinalized'] as bool? ?? false,
        notes: json['notes'] as String? ?? '',
        version: json['version'] as int? ?? 1,
        createdAt: DateTime.parse(json['createdAt'] as String),
        updatedAt: DateTime.parse(json['updatedAt'] as String),
      );

  // --- PartnerSettlement ---
  Map<String, dynamic> serializePartnerSettlement(PartnerSettlement entity) => {
    'id': entity.id,
    'fairId': entity.fairId,
    'partnerId': entity.partnerId,
    'partnerName': entity.partnerName,
    'settlementDate': entity.settlementDate.toIso8601String(),
    'capitalInvestedPaise': entity.capitalInvestedPaise,
    'nonCashContributionsPaise': entity.nonCashContributionsPaise,
    'partnerLoansDisbursedPaise': entity.partnerLoansDisbursedPaise,
    'partnerLoansRepaidPaise': entity.partnerLoansRepaidPaise,
    'outstandingLoanPaise': entity.outstandingLoanPaise,
    'personallyPaidExpensesPaise': entity.personallyPaidExpensesPaise,
    'reimbursementsReceivedPaise': entity.reimbursementsReceivedPaise,
    'outstandingReimbursementPaise': entity.outstandingReimbursementPaise,
    'profitSharePercentage': entity.profitSharePercentage,
    'profitSharePaise': entity.profitSharePaise,
    'capitalReturnedPaise': entity.capitalReturnedPaise,
    'totalDistributedPaise': entity.totalDistributedPaise,
    'previousDrawingsPaise': entity.previousDrawingsPaise,
    'netPayablePaise': entity.netPayablePaise,
    'payoutStatus': entity.payoutStatus.name,
    'notes': entity.notes,
    'createdAt': entity.createdAt.toIso8601String(),
    'updatedAt': entity.updatedAt.toIso8601String(),
  };

  PartnerSettlement deserializePartnerSettlement(Map<String, dynamic> json) => PartnerSettlement(
    id: json['id'] as String,
    fairId: json['fairId'] as String,
    partnerId: json['partnerId'] as String,
    partnerName: json['partnerName'] as String,
    settlementDate: DateTime.parse(json['settlementDate'] as String),
    capitalInvestedPaise: json['capitalInvestedPaise'] as int? ?? 0,
    nonCashContributionsPaise: json['nonCashContributionsPaise'] as int? ?? 0,
    partnerLoansDisbursedPaise: json['partnerLoansDisbursedPaise'] as int? ?? 0,
    partnerLoansRepaidPaise: json['partnerLoansRepaidPaise'] as int? ?? 0,
    outstandingLoanPaise: json['outstandingLoanPaise'] as int? ?? 0,
    personallyPaidExpensesPaise: json['personallyPaidExpensesPaise'] as int? ?? 0,
    reimbursementsReceivedPaise: json['reimbursementsReceivedPaise'] as int? ?? 0,
    outstandingReimbursementPaise: json['outstandingReimbursementPaise'] as int? ?? 0,
    profitSharePercentage: (json['profitSharePercentage'] as num?)?.toDouble() ?? 0.0,
    profitSharePaise: json['profitSharePaise'] as int? ?? 0,
    capitalReturnedPaise: json['capitalReturnedPaise'] as int? ?? 0,
    totalDistributedPaise: json['totalDistributedPaise'] as int? ?? 0,
    previousDrawingsPaise: json['previousDrawingsPaise'] as int? ?? 0,
    netPayablePaise: json['netPayablePaise'] as int? ?? 0,
    payoutStatus: SettlementPayoutStatus.fromString(json['payoutStatus'] as String?),
    notes: json['notes'] as String? ?? '',
    createdAt: DateTime.parse(json['createdAt'] as String),
    updatedAt: DateTime.parse(json['updatedAt'] as String),
  );

  // --- ProvisionalCostResolution ---
  Map<String, dynamic> serializeProvisionalCostResolution(ProvisionalCostResolution entity) => {
    'id': entity.id,
    'fairId': entity.fairId,
    'saleReceiptId': entity.saleReceiptId,
    'saleItemId': entity.saleItemId,
    'bookId': entity.bookId,
    'reconciledQuantity': entity.reconciledQuantity,
    'originalEstimatedCostPaise': entity.originalEstimatedCostPaise,
    'finalUnitCostPaise': entity.finalUnitCostPaise,
    'purchaseBatchId': entity.purchaseBatchId,
    'purchaseItemId': entity.purchaseItemId,
    'reconciledByUserId': entity.reconciledByUserId,
    'notes': entity.notes,
    'reconciledAt': entity.reconciledAt.toIso8601String(),
  };

  ProvisionalCostResolution deserializeProvisionalCostResolution(Map<String, dynamic> json) =>
      ProvisionalCostResolution(
        id: json['id'] as String,
        fairId: json['fairId'] as String,
        saleReceiptId: json['saleReceiptId'] as String,
        saleItemId: json['saleItemId'] as String,
        bookId: json['bookId'] as String,
        reconciledQuantity: json['reconciledQuantity'] as int? ?? 1,
        originalEstimatedCostPaise: json['originalEstimatedCostPaise'] as int? ?? 0,
        finalUnitCostPaise: json['finalUnitCostPaise'] as int? ?? 0,
        purchaseBatchId: json['purchaseBatchId'] as String? ?? '',
        purchaseItemId: json['purchaseItemId'] as String? ?? '',
        reconciledByUserId: json['reconciledByUserId'] as String? ?? '',
        notes: json['notes'] as String? ?? '',
        reconciledAt: DateTime.parse(json['reconciledAt'] as String),
      );

  // --- InventoryTransfer ---
  Map<String, dynamic> serializeInventoryTransfer(InventoryTransfer entity) => {
    'id': entity.id,
    'sourceFairId': entity.sourceFairId,
    'destinationFairId': entity.destinationFairId,
    'transferDate': entity.transferDate.toIso8601String(),
    'responsiblePartnerId': entity.responsiblePartnerId,
    'itemsJson': entity.itemsJson,
    'status': entity.status.name,
    'notes': entity.notes,
    'approvedByPartnerId': entity.approvedByPartnerId,
    'sourceMovementIds': entity.sourceMovementIds,
    'destinationMovementIds': entity.destinationMovementIds,
    'createdAt': entity.createdAt.toIso8601String(),
    'updatedAt': entity.updatedAt.toIso8601String(),
  };

  InventoryTransfer deserializeInventoryTransfer(Map<String, dynamic> json) {
    List<TransferItem> transferItems = [];
    final rawItems = json['itemsJson'];
    if (rawItems is String) {
      try {
        final decoded = jsonDecode(rawItems);
        if (decoded is List) {
          transferItems = decoded
              .map((i) => TransferItem.fromMap(i as Map<String, dynamic>))
              .toList();
        }
      } catch (_) {}
    }

    return InventoryTransfer(
      id: json['id'] as String,
      sourceFairId: json['sourceFairId'] as String,
      destinationFairId: json['destinationFairId'] as String,
      transferDate: DateTime.parse(json['transferDate'] as String),
      responsiblePartnerId: json['responsiblePartnerId'] as String,
      items: transferItems,
      status: TransferStatus.fromString(json['status'] as String?),
      notes: json['notes'] as String? ?? '',
      approvedByPartnerId: json['approvedByPartnerId'] as String?,
      sourceMovementIds: List<String>.from(json['sourceMovementIds'] as List? ?? []),
      destinationMovementIds: List<String>.from(json['destinationMovementIds'] as List? ?? []),
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
    );
  }

  // --- FairClosingSnapshot ---
  Map<String, dynamic> serializeFairClosingSnapshot(FairClosingSnapshot entity) => {
    'id': entity.id,
    'fairId': entity.fairId,
    'closedAt': entity.closedAt.toIso8601String(),
    'closedByUserId': entity.closedByUserId,
    'fairDetailsJson': entity.fairDetailsJson,
    'financialMetricsJson': entity.financialMetricsJson,
    'inventoryValuationJson': entity.inventoryValuationJson,
    'partnerContributionsJson': entity.partnerContributionsJson,
    'partnerObligationsJson': entity.partnerObligationsJson,
    'profitSharingAgreementJson': entity.profitSharingAgreementJson,
    'partnerSettlementsJson': entity.partnerSettlementsJson,
    'approvalsJson': entity.approvalsJson,
    'unresolvedProvisionalItemsCount': entity.unresolvedProvisionalItemsCount,
    'totalHoldbackPaise': entity.totalHoldbackPaise,
    'isReopened': entity.isReopened,
    'reopenedAt': entity.reopenedAt?.toIso8601String(),
    'reopenedByUserId': entity.reopenedByUserId,
    'reopeningReason': entity.reopeningReason,
    'notes': entity.notes,
    'createdAt': entity.createdAt.toIso8601String(),
    'updatedAt': entity.updatedAt.toIso8601String(),
  };

  FairClosingSnapshot deserializeFairClosingSnapshot(Map<String, dynamic> json) =>
      FairClosingSnapshot(
        id: json['id'] as String,
        fairId: json['fairId'] as String,
        closedAt: DateTime.parse(json['closedAt'] as String),
        closedByUserId: json['closedByUserId'] as String? ?? 'Admin',
        fairDetailsJson: json['fairDetailsJson'] as String? ?? '{}',
        financialMetricsJson: json['financialMetricsJson'] as String? ?? '{}',
        inventoryValuationJson: json['inventoryValuationJson'] as String? ?? '{}',
        partnerContributionsJson: json['partnerContributionsJson'] as String? ?? '{}',
        partnerObligationsJson: json['partnerObligationsJson'] as String? ?? '{}',
        profitSharingAgreementJson: json['profitSharingAgreementJson'] as String? ?? '{}',
        partnerSettlementsJson: json['partnerSettlementsJson'] as String? ?? '[]',
        approvalsJson: json['approvalsJson'] as String? ?? '[]',
        unresolvedProvisionalItemsCount: json['unresolvedProvisionalItemsCount'] as int? ?? 0,
        totalHoldbackPaise: json['totalHoldbackPaise'] as int? ?? 0,
        isReopened: json['isReopened'] as bool? ?? false,
        reopenedAt: json['reopenedAt'] != null ? DateTime.parse(json['reopenedAt'] as String) : null,
        reopenedByUserId: json['reopenedByUserId'] as String?,
        reopeningReason: json['reopeningReason'] as String?,
        notes: json['notes'] as String? ?? '',
        createdAt: DateTime.parse(json['createdAt'] as String),
        updatedAt: DateTime.parse(json['updatedAt'] as String),
      );

  // --- PartnerLoan ---
  Map<String, dynamic> serializePartnerLoan(PartnerLoan entity) => {
    'id': entity.id,
    'fairId': entity.fairId,
    'partnerId': entity.partnerId,
    'partnerName': entity.partnerName,
    'loanAmountPaise': entity.loanAmountPaise,
    'disbursedAmountPaise': entity.disbursedAmountPaise,
    'repaidAmountPaise': entity.repaidAmountPaise,
    'loanDate': entity.loanDate.toIso8601String(),
    'paymentMethod': entity.paymentMethod,
    'destinationAccountId': entity.destinationAccountId,
    'status': entity.status.name,
    'terms': entity.terms,
    'notes': entity.notes,
    'createdAt': entity.createdAt.toIso8601String(),
    'updatedAt': entity.updatedAt.toIso8601String(),
  };

  PartnerLoan deserializePartnerLoan(Map<String, dynamic> json) => PartnerLoan(
    id: json['id'] as String,
    fairId: json['fairId'] as String,
    partnerId: json['partnerId'] as String,
    partnerName: json['partnerName'] as String,
    loanAmountPaise: json['loanAmountPaise'] as int,
    disbursedAmountPaise: json['disbursedAmountPaise'] as int,
    repaidAmountPaise: json['repaidAmountPaise'] as int? ?? 0,
    loanDate: DateTime.parse(json['loanDate'] as String),
    paymentMethod: json['paymentMethod'] as String,
    destinationAccountId: json['destinationAccountId'] as String?,
    status: PartnerLoanStatus.fromString(json['status'] as String?),
    terms: json['terms'] as String? ?? '',
    notes: json['notes'] as String? ?? '',
    createdAt: DateTime.parse(json['createdAt'] as String),
    updatedAt: DateTime.parse(json['updatedAt'] as String),
  );
}
