import 'package:flutter/foundation.dart';

/// Filter criteria applied across report generations and exports.
@immutable
class ReportFilter {
  const ReportFilter({
    this.fairId,
    this.startDate,
    this.endDate,
    this.partnerId,
    this.cashierId,
    this.supplierId,
    this.expenseCategoryId,
    this.paymentMethod,
    this.receiptId,
    this.includeProvisional = true,
  });

  final String? fairId;
  final DateTime? startDate;
  final DateTime? endDate;
  final String? partnerId;
  final String? cashierId;
  final String? supplierId;
  final String? expenseCategoryId;
  final String? paymentMethod;
  final String? receiptId;
  final bool includeProvisional;

  ReportFilter copyWith({
    String? fairId,
    DateTime? startDate,
    DateTime? endDate,
    String? partnerId,
    String? cashierId,
    String? supplierId,
    String? expenseCategoryId,
    String? paymentMethod,
    String? receiptId,
    bool? includeProvisional,
  }) {
    return ReportFilter(
      fairId: fairId ?? this.fairId,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      partnerId: partnerId ?? this.partnerId,
      cashierId: cashierId ?? this.cashierId,
      supplierId: supplierId ?? this.supplierId,
      expenseCategoryId: expenseCategoryId ?? this.expenseCategoryId,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      receiptId: receiptId ?? this.receiptId,
      includeProvisional: includeProvisional ?? this.includeProvisional,
    );
  }

  bool isWithinDateRange(DateTime date) {
    if (startDate != null && date.isBefore(startDate!)) return false;
    if (endDate != null) {
      // Inclusive end of day comparison
      final endOfDay = DateTime(
        endDate!.year,
        endDate!.month,
        endDate!.day,
        23,
        59,
        59,
        999,
      );
      if (date.isAfter(endOfDay)) return false;
    }
    return true;
  }
}
