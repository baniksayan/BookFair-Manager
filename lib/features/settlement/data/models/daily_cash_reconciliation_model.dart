import 'package:hive/hive.dart';

import '../../../../core/database/database_constants.dart';
import '../../domain/entities/daily_cash_reconciliation.dart';

/// Hive database model for [DailyCashReconciliation].
class DailyCashReconciliationModel extends HiveObject {
  DailyCashReconciliationModel({
    required this.id,
    required this.fairId,
    required this.reconciliationDateEpoch,
    required this.openingFloatPaise,
    required this.cashSalesPaise,
    required this.cashRefundsPaise,
    required this.cashExpensesPaise,
    required this.cashPartnerContributionsPaise,
    required this.cashWithdrawalsPaise,
    required this.actualPhysicalCashPaise,
    required this.upiSalesPaise,
    required this.upiSettledPaise,
    required this.reconciledByUserId,
    required this.notes,
    required this.createdAtEpoch,
    required this.updatedAtEpoch,
  });

  factory DailyCashReconciliationModel.fromEntity(
    DailyCashReconciliation entity,
  ) {
    return DailyCashReconciliationModel(
      id: entity.id,
      fairId: entity.fairId,
      reconciliationDateEpoch: entity.reconciliationDate.millisecondsSinceEpoch,
      openingFloatPaise: entity.openingFloatPaise,
      cashSalesPaise: entity.cashSalesPaise,
      cashRefundsPaise: entity.cashRefundsPaise,
      cashExpensesPaise: entity.cashExpensesPaise,
      cashPartnerContributionsPaise: entity.cashPartnerContributionsPaise,
      cashWithdrawalsPaise: entity.cashWithdrawalsPaise,
      actualPhysicalCashPaise: entity.actualPhysicalCashPaise,
      upiSalesPaise: entity.upiSalesPaise,
      upiSettledPaise: entity.upiSettledPaise,
      reconciledByUserId: entity.reconciledByUserId,
      notes: entity.notes,
      createdAtEpoch: entity.createdAt.millisecondsSinceEpoch,
      updatedAtEpoch: entity.updatedAt.millisecondsSinceEpoch,
    );
  }

  final String id;
  final String fairId;
  final int reconciliationDateEpoch;
  final int openingFloatPaise;
  final int cashSalesPaise;
  final int cashRefundsPaise;
  final int cashExpensesPaise;
  final int cashPartnerContributionsPaise;
  final int cashWithdrawalsPaise;
  final int actualPhysicalCashPaise;
  final int upiSalesPaise;
  final int upiSettledPaise;
  final String reconciledByUserId;
  final String notes;
  final int createdAtEpoch;
  final int updatedAtEpoch;

  DailyCashReconciliation toEntity() {
    return DailyCashReconciliation(
      id: id,
      fairId: fairId,
      reconciliationDate: DateTime.fromMillisecondsSinceEpoch(
        reconciliationDateEpoch,
      ),
      openingFloatPaise: openingFloatPaise,
      cashSalesPaise: cashSalesPaise,
      cashRefundsPaise: cashRefundsPaise,
      cashExpensesPaise: cashExpensesPaise,
      cashPartnerContributionsPaise: cashPartnerContributionsPaise,
      cashWithdrawalsPaise: cashWithdrawalsPaise,
      actualPhysicalCashPaise: actualPhysicalCashPaise,
      upiSalesPaise: upiSalesPaise,
      upiSettledPaise: upiSettledPaise,
      reconciledByUserId: reconciledByUserId,
      notes: notes,
      createdAt: DateTime.fromMillisecondsSinceEpoch(createdAtEpoch),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(updatedAtEpoch),
    );
  }
}

/// Binary serializer and deserializer for [DailyCashReconciliationModel].
class DailyCashReconciliationAdapter
    extends TypeAdapter<DailyCashReconciliationModel> {
  @override
  final int typeId = DatabaseConstants.dailyCashReconciliationTypeId;

  @override
  DailyCashReconciliationModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return DailyCashReconciliationModel(
      id: fields[0] as String,
      fairId: fields[1] as String,
      reconciliationDateEpoch: fields[2] as int,
      openingFloatPaise: fields[3] as int,
      cashSalesPaise: fields[4] as int,
      cashRefundsPaise: fields[5] as int,
      cashExpensesPaise: fields[6] as int,
      cashPartnerContributionsPaise: fields[7] as int,
      cashWithdrawalsPaise: fields[8] as int,
      actualPhysicalCashPaise: fields[9] as int,
      upiSalesPaise: fields[10] as int,
      upiSettledPaise: fields[11] as int,
      reconciledByUserId: fields[12] as String,
      notes: fields[13] as String? ?? '',
      createdAtEpoch: fields[14] as int,
      updatedAtEpoch: fields[15] as int,
    );
  }

  @override
  void write(BinaryWriter writer, DailyCashReconciliationModel obj) {
    writer
      ..writeByte(16)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.fairId)
      ..writeByte(2)
      ..write(obj.reconciliationDateEpoch)
      ..writeByte(3)
      ..write(obj.openingFloatPaise)
      ..writeByte(4)
      ..write(obj.cashSalesPaise)
      ..writeByte(5)
      ..write(obj.cashRefundsPaise)
      ..writeByte(6)
      ..write(obj.cashExpensesPaise)
      ..writeByte(7)
      ..write(obj.cashPartnerContributionsPaise)
      ..writeByte(8)
      ..write(obj.cashWithdrawalsPaise)
      ..writeByte(9)
      ..write(obj.actualPhysicalCashPaise)
      ..writeByte(10)
      ..write(obj.upiSalesPaise)
      ..writeByte(11)
      ..write(obj.upiSettledPaise)
      ..writeByte(12)
      ..write(obj.reconciledByUserId)
      ..writeByte(13)
      ..write(obj.notes)
      ..writeByte(14)
      ..write(obj.createdAtEpoch)
      ..writeByte(15)
      ..write(obj.updatedAtEpoch);
  }
}
