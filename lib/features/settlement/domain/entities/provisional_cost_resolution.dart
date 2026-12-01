import 'package:flutter/foundation.dart';

/// Domain entity recording the explicit reconciliation of a provisional cost sale line item
/// against an actual purchase batch without destructively altering the original historical sale.
@immutable
class ProvisionalCostResolution {
  const ProvisionalCostResolution({
    required this.id,
    required this.fairId,
    required this.saleReceiptId,
    required this.saleItemId,
    required this.bookId,
    required this.reconciledQuantity,
    required this.originalEstimatedCostPaise,
    required this.finalUnitCostPaise,
    required this.purchaseBatchId,
    required this.purchaseItemId,
    required this.reconciledByUserId,
    this.notes = '',
    required this.reconciledAt,
  });

  final String id;
  final String fairId;
  final String saleReceiptId;
  final String saleItemId;
  final String bookId;
  final int reconciledQuantity;

  /// Original estimated unit cost basis assigned during the override checkout (paise)
  final int originalEstimatedCostPaise;

  /// Actual unit cost basis determined from the linked purchase batch item (paise)
  final int finalUnitCostPaise;

  /// Net adjustment to COGS for this reconciled line:
  /// (finalUnitCostPaise - originalEstimatedCostPaise) * reconciledQuantity
  int get costAdjustmentPaise =>
      (finalUnitCostPaise - originalEstimatedCostPaise) * reconciledQuantity;

  final String purchaseBatchId;
  final String purchaseItemId;
  final String reconciledByUserId;
  final String notes;
  final DateTime reconciledAt;

  ProvisionalCostResolution copyWith({
    String? id,
    String? fairId,
    String? saleReceiptId,
    String? saleItemId,
    String? bookId,
    int? reconciledQuantity,
    int? originalEstimatedCostPaise,
    int? finalUnitCostPaise,
    String? purchaseBatchId,
    String? purchaseItemId,
    String? reconciledByUserId,
    String? notes,
    DateTime? reconciledAt,
  }) {
    return ProvisionalCostResolution(
      id: id ?? this.id,
      fairId: fairId ?? this.fairId,
      saleReceiptId: saleReceiptId ?? this.saleReceiptId,
      saleItemId: saleItemId ?? this.saleItemId,
      bookId: bookId ?? this.bookId,
      reconciledQuantity: reconciledQuantity ?? this.reconciledQuantity,
      originalEstimatedCostPaise:
          originalEstimatedCostPaise ?? this.originalEstimatedCostPaise,
      finalUnitCostPaise: finalUnitCostPaise ?? this.finalUnitCostPaise,
      purchaseBatchId: purchaseBatchId ?? this.purchaseBatchId,
      purchaseItemId: purchaseItemId ?? this.purchaseItemId,
      reconciledByUserId: reconciledByUserId ?? this.reconciledByUserId,
      notes: notes ?? this.notes,
      reconciledAt: reconciledAt ?? this.reconciledAt,
    );
  }
}
