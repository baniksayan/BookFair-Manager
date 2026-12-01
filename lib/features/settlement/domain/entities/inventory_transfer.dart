import 'dart:convert';

import 'package:flutter/foundation.dart';

enum TransferStatus {
  pending,
  completed,
  cancelled;

  String get displayName {
    switch (this) {
      case TransferStatus.pending:
        return 'Pending';
      case TransferStatus.completed:
        return 'Completed';
      case TransferStatus.cancelled:
        return 'Cancelled / Reversed';
    }
  }

  static TransferStatus fromString(String? val) {
    switch (val?.toLowerCase()) {
      case 'completed':
        return TransferStatus.completed;
      case 'cancelled':
        return TransferStatus.cancelled;
      case 'pending':
      default:
        return TransferStatus.pending;
    }
  }
}

/// An individual line item within an inventory carry-forward or transfer batch.
@immutable
class TransferItem {
  const TransferItem({
    required this.bookId,
    required this.bookTitle,
    this.isbn = '',
    required this.quantity,
    required this.unitCostBasisPaise,
  });

  final String bookId;
  final String bookTitle;
  final String isbn;
  final int quantity;
  final int unitCostBasisPaise;

  int get totalValuationPaise => quantity * unitCostBasisPaise;

  Map<String, dynamic> toMap() => {
    'bookId': bookId,
    'bookTitle': bookTitle,
    'isbn': isbn,
    'quantity': quantity,
    'unitCostBasisPaise': unitCostBasisPaise,
  };

  factory TransferItem.fromMap(Map<String, dynamic> map) => TransferItem(
    bookId: map['bookId'] as String? ?? '',
    bookTitle: map['bookTitle'] as String? ?? '',
    isbn: map['isbn'] as String? ?? '',
    quantity: (map['quantity'] as num?)?.toInt() ?? 0,
    unitCostBasisPaise: (map['unitCostBasisPaise'] as num?)?.toInt() ?? 0,
  );
}

/// Domain entity representing a formal, journalled inventory carry-forward between two fairs.
@immutable
class InventoryTransfer {
  const InventoryTransfer({
    required this.id,
    required this.sourceFairId,
    required this.destinationFairId,
    required this.transferDate,
    required this.responsiblePartnerId,
    required this.items,
    this.status = TransferStatus.completed,
    this.notes = '',
    this.approvedByPartnerId,
    this.sourceMovementIds = const [],
    this.destinationMovementIds = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String sourceFairId;
  final String destinationFairId;
  final DateTime transferDate;
  final String responsiblePartnerId;
  final List<TransferItem> items;
  final TransferStatus status;
  final String notes;
  final String? approvedByPartnerId;
  final List<String> sourceMovementIds;
  final List<String> destinationMovementIds;
  final DateTime createdAt;
  final DateTime updatedAt;

  int get totalUnitsTransferred =>
      items.fold<int>(0, (sum, item) => sum + item.quantity);

  int get totalValuationPaise =>
      items.fold<int>(0, (sum, item) => sum + item.totalValuationPaise);

  String get itemsJson => jsonEncode(items.map((i) => i.toMap()).toList());

  InventoryTransfer copyWith({
    String? id,
    String? sourceFairId,
    String? destinationFairId,
    DateTime? transferDate,
    String? responsiblePartnerId,
    List<TransferItem>? items,
    TransferStatus? status,
    String? notes,
    String? approvedByPartnerId,
    List<String>? sourceMovementIds,
    List<String>? destinationMovementIds,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return InventoryTransfer(
      id: id ?? this.id,
      sourceFairId: sourceFairId ?? this.sourceFairId,
      destinationFairId: destinationFairId ?? this.destinationFairId,
      transferDate: transferDate ?? this.transferDate,
      responsiblePartnerId: responsiblePartnerId ?? this.responsiblePartnerId,
      items: items ?? this.items,
      status: status ?? this.status,
      notes: notes ?? this.notes,
      approvedByPartnerId: approvedByPartnerId ?? this.approvedByPartnerId,
      sourceMovementIds: sourceMovementIds ?? this.sourceMovementIds,
      destinationMovementIds:
          destinationMovementIds ?? this.destinationMovementIds,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
