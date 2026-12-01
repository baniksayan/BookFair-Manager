import 'package:hive/hive.dart';

import '../../../../core/database/database_constants.dart';
import '../../domain/entities/partner_settlement.dart';

/// Hive database model for [PartnerSettlement].
class PartnerSettlementModel extends HiveObject {
  PartnerSettlementModel({
    required this.id,
    required this.fairId,
    required this.partnerId,
    required this.partnerName,
    required this.settlementDateEpoch,
    required this.capitalInvestedPaise,
    required this.nonCashContributionsPaise,
    required this.partnerLoansDisbursedPaise,
    required this.partnerLoansRepaidPaise,
    required this.outstandingLoanPaise,
    required this.personallyPaidExpensesPaise,
    required this.reimbursementsReceivedPaise,
    required this.outstandingReimbursementPaise,
    required this.profitSharePercentage,
    required this.profitSharePaise,
    required this.capitalReturnedPaise,
    required this.totalDistributedPaise,
    this.previousDrawingsPaise = 0,
    required this.netPayablePaise,
    required this.payoutStatus,
    required this.notes,
    required this.createdAtEpoch,
    required this.updatedAtEpoch,
  });

  factory PartnerSettlementModel.fromEntity(PartnerSettlement entity) {
    return PartnerSettlementModel(
      id: entity.id,
      fairId: entity.fairId,
      partnerId: entity.partnerId,
      partnerName: entity.partnerName,
      settlementDateEpoch: entity.settlementDate.millisecondsSinceEpoch,
      capitalInvestedPaise: entity.capitalInvestedPaise,
      nonCashContributionsPaise: entity.nonCashContributionsPaise,
      partnerLoansDisbursedPaise: entity.partnerLoansDisbursedPaise,
      partnerLoansRepaidPaise: entity.partnerLoansRepaidPaise,
      outstandingLoanPaise: entity.outstandingLoanPaise,
      personallyPaidExpensesPaise: entity.personallyPaidExpensesPaise,
      reimbursementsReceivedPaise: entity.reimbursementsReceivedPaise,
      outstandingReimbursementPaise: entity.outstandingReimbursementPaise,
      profitSharePercentage: entity.profitSharePercentage,
      profitSharePaise: entity.profitSharePaise,
      capitalReturnedPaise: entity.capitalReturnedPaise,
      totalDistributedPaise: entity.totalDistributedPaise,
      previousDrawingsPaise: entity.previousDrawingsPaise,
      netPayablePaise: entity.netPayablePaise,
      payoutStatus: entity.payoutStatus.name,
      notes: entity.notes,
      createdAtEpoch: entity.createdAt.millisecondsSinceEpoch,
      updatedAtEpoch: entity.updatedAt.millisecondsSinceEpoch,
    );
  }

  final String id;
  final String fairId;
  final String partnerId;
  final String partnerName;
  final int settlementDateEpoch;
  final int capitalInvestedPaise;
  final int nonCashContributionsPaise;
  final int partnerLoansDisbursedPaise;
  final int partnerLoansRepaidPaise;
  final int outstandingLoanPaise;
  final int personallyPaidExpensesPaise;
  final int reimbursementsReceivedPaise;
  final int outstandingReimbursementPaise;
  final double profitSharePercentage;
  final int profitSharePaise;
  final int capitalReturnedPaise;
  final int totalDistributedPaise;
  final int previousDrawingsPaise;
  final int netPayablePaise;
  final String payoutStatus;
  final String notes;
  final int createdAtEpoch;
  final int updatedAtEpoch;

  PartnerSettlement toEntity() {
    return PartnerSettlement(
      id: id,
      fairId: fairId,
      partnerId: partnerId,
      partnerName: partnerName,
      settlementDate: DateTime.fromMillisecondsSinceEpoch(settlementDateEpoch),
      capitalInvestedPaise: capitalInvestedPaise,
      nonCashContributionsPaise: nonCashContributionsPaise,
      partnerLoansDisbursedPaise: partnerLoansDisbursedPaise,
      partnerLoansRepaidPaise: partnerLoansRepaidPaise,
      outstandingLoanPaise: outstandingLoanPaise,
      personallyPaidExpensesPaise: personallyPaidExpensesPaise,
      reimbursementsReceivedPaise: reimbursementsReceivedPaise,
      outstandingReimbursementPaise: outstandingReimbursementPaise,
      profitSharePercentage: profitSharePercentage,
      profitSharePaise: profitSharePaise,
      capitalReturnedPaise: capitalReturnedPaise,
      totalDistributedPaise: totalDistributedPaise,
      previousDrawingsPaise: previousDrawingsPaise,
      netPayablePaise: netPayablePaise,
      payoutStatus: SettlementPayoutStatus.fromString(payoutStatus),
      notes: notes,
      createdAt: DateTime.fromMillisecondsSinceEpoch(createdAtEpoch),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(updatedAtEpoch),
    );
  }
}

/// Binary serializer and deserializer for [PartnerSettlementModel].
class PartnerSettlementAdapter extends TypeAdapter<PartnerSettlementModel> {
  @override
  final int typeId = DatabaseConstants.partnerSettlementTypeId;

  @override
  PartnerSettlementModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return PartnerSettlementModel(
      id: fields[0] as String,
      fairId: fields[1] as String,
      partnerId: fields[2] as String,
      partnerName: fields[3] as String,
      settlementDateEpoch: fields[4] as int,
      capitalInvestedPaise: fields[5] as int,
      nonCashContributionsPaise: fields[6] as int,
      partnerLoansDisbursedPaise: fields[7] as int,
      partnerLoansRepaidPaise: fields[8] as int,
      outstandingLoanPaise: fields[9] as int,
      personallyPaidExpensesPaise: fields[10] as int,
      reimbursementsReceivedPaise: fields[11] as int,
      outstandingReimbursementPaise: fields[12] as int,
      profitSharePercentage: (fields[13] as num).toDouble(),
      profitSharePaise: fields[14] as int,
      capitalReturnedPaise: fields[15] as int? ?? 0,
      totalDistributedPaise: fields[16] as int? ?? 0,
      previousDrawingsPaise: fields[22] as int? ?? 0,
      netPayablePaise: fields[17] as int,
      payoutStatus: fields[18] as String? ?? 'draft',
      notes: fields[19] as String? ?? '',
      createdAtEpoch: fields[20] as int,
      updatedAtEpoch: fields[21] as int,
    );
  }

  @override
  void write(BinaryWriter writer, PartnerSettlementModel obj) {
    writer
      ..writeByte(23)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.fairId)
      ..writeByte(2)
      ..write(obj.partnerId)
      ..writeByte(3)
      ..write(obj.partnerName)
      ..writeByte(4)
      ..write(obj.settlementDateEpoch)
      ..writeByte(5)
      ..write(obj.capitalInvestedPaise)
      ..writeByte(6)
      ..write(obj.nonCashContributionsPaise)
      ..writeByte(7)
      ..write(obj.partnerLoansDisbursedPaise)
      ..writeByte(8)
      ..write(obj.partnerLoansRepaidPaise)
      ..writeByte(9)
      ..write(obj.outstandingLoanPaise)
      ..writeByte(10)
      ..write(obj.personallyPaidExpensesPaise)
      ..writeByte(11)
      ..write(obj.reimbursementsReceivedPaise)
      ..writeByte(12)
      ..write(obj.outstandingReimbursementPaise)
      ..writeByte(13)
      ..write(obj.profitSharePercentage)
      ..writeByte(14)
      ..write(obj.profitSharePaise)
      ..writeByte(15)
      ..write(obj.capitalReturnedPaise)
      ..writeByte(16)
      ..write(obj.totalDistributedPaise)
      ..writeByte(17)
      ..write(obj.netPayablePaise)
      ..writeByte(18)
      ..write(obj.payoutStatus)
      ..writeByte(19)
      ..write(obj.notes)
      ..writeByte(20)
      ..write(obj.createdAtEpoch)
      ..writeByte(21)
      ..write(obj.updatedAtEpoch)
      ..writeByte(22)
      ..write(obj.previousDrawingsPaise);
  }
}
