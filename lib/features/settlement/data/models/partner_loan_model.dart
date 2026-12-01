import 'package:hive/hive.dart';

import '../../../../core/database/database_constants.dart';
import '../../domain/entities/partner_loan.dart';

/// Hive database model for [PartnerLoan].
class PartnerLoanModel extends HiveObject {
  PartnerLoanModel({
    required this.id,
    required this.fairId,
    required this.partnerId,
    required this.partnerName,
    required this.loanAmountPaise,
    required this.disbursedAmountPaise,
    required this.repaidAmountPaise,
    required this.loanDateEpoch,
    required this.paymentMethod,
    this.destinationAccountId,
    required this.status,
    required this.terms,
    required this.notes,
    required this.createdAtEpoch,
    required this.updatedAtEpoch,
  });

  factory PartnerLoanModel.fromEntity(PartnerLoan entity) {
    return PartnerLoanModel(
      id: entity.id,
      fairId: entity.fairId,
      partnerId: entity.partnerId,
      partnerName: entity.partnerName,
      loanAmountPaise: entity.loanAmountPaise,
      disbursedAmountPaise: entity.disbursedAmountPaise,
      repaidAmountPaise: entity.repaidAmountPaise,
      loanDateEpoch: entity.loanDate.millisecondsSinceEpoch,
      paymentMethod: entity.paymentMethod,
      destinationAccountId: entity.destinationAccountId,
      status: entity.status.name,
      terms: entity.terms,
      notes: entity.notes,
      createdAtEpoch: entity.createdAt.millisecondsSinceEpoch,
      updatedAtEpoch: entity.updatedAt.millisecondsSinceEpoch,
    );
  }

  final String id;
  final String fairId;
  final String partnerId;
  final String partnerName;
  final int loanAmountPaise;
  final int disbursedAmountPaise;
  final int repaidAmountPaise;
  final int loanDateEpoch;
  final String paymentMethod;
  final String? destinationAccountId;
  final String status;
  final String terms;
  final String notes;
  final int createdAtEpoch;
  final int updatedAtEpoch;

  PartnerLoan toEntity() {
    return PartnerLoan(
      id: id,
      fairId: fairId,
      partnerId: partnerId,
      partnerName: partnerName,
      loanAmountPaise: loanAmountPaise,
      disbursedAmountPaise: disbursedAmountPaise,
      repaidAmountPaise: repaidAmountPaise,
      loanDate: DateTime.fromMillisecondsSinceEpoch(loanDateEpoch),
      paymentMethod: paymentMethod,
      destinationAccountId: destinationAccountId,
      status: PartnerLoanStatus.fromString(status),
      terms: terms,
      notes: notes,
      createdAt: DateTime.fromMillisecondsSinceEpoch(createdAtEpoch),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(updatedAtEpoch),
    );
  }
}

/// Binary serializer and deserializer for [PartnerLoanModel].
class PartnerLoanAdapter extends TypeAdapter<PartnerLoanModel> {
  @override
  final int typeId = DatabaseConstants.partnerLoanTypeId;

  @override
  PartnerLoanModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return PartnerLoanModel(
      id: fields[0] as String,
      fairId: fields[1] as String,
      partnerId: fields[2] as String,
      partnerName: fields[3] as String,
      loanAmountPaise: fields[4] as int,
      disbursedAmountPaise: fields[5] as int,
      repaidAmountPaise: fields[6] as int? ?? 0,
      loanDateEpoch: fields[7] as int,
      paymentMethod: fields[8] as String? ?? 'cash',
      destinationAccountId: fields[9] as String?,
      status: fields[10] as String? ?? 'active',
      terms: fields[11] as String? ?? '',
      notes: fields[12] as String? ?? '',
      createdAtEpoch: fields[13] as int,
      updatedAtEpoch: fields[14] as int,
    );
  }

  @override
  void write(BinaryWriter writer, PartnerLoanModel obj) {
    writer
      ..writeByte(15)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.fairId)
      ..writeByte(2)
      ..write(obj.partnerId)
      ..writeByte(3)
      ..write(obj.partnerName)
      ..writeByte(4)
      ..write(obj.loanAmountPaise)
      ..writeByte(5)
      ..write(obj.disbursedAmountPaise)
      ..writeByte(6)
      ..write(obj.repaidAmountPaise)
      ..writeByte(7)
      ..write(obj.loanDateEpoch)
      ..writeByte(8)
      ..write(obj.paymentMethod)
      ..writeByte(9)
      ..write(obj.destinationAccountId)
      ..writeByte(10)
      ..write(obj.status)
      ..writeByte(11)
      ..write(obj.terms)
      ..writeByte(12)
      ..write(obj.notes)
      ..writeByte(13)
      ..write(obj.createdAtEpoch)
      ..writeByte(14)
      ..write(obj.updatedAtEpoch);
  }
}
