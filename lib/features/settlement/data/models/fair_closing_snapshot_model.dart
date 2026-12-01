import 'package:hive/hive.dart';

import '../../../../core/database/database_constants.dart';
import '../../domain/entities/fair_closing_snapshot.dart';

/// Hive database model for [FairClosingSnapshot].
class FairClosingSnapshotModel extends HiveObject {
  FairClosingSnapshotModel({
    required this.id,
    required this.fairId,
    required this.closedAtEpoch,
    required this.closedByUserId,
    required this.fairDetailsJson,
    required this.financialMetricsJson,
    required this.inventoryValuationJson,
    required this.partnerContributionsJson,
    required this.partnerObligationsJson,
    required this.profitSharingAgreementJson,
    required this.partnerSettlementsJson,
    required this.approvalsJson,
    required this.unresolvedProvisionalItemsCount,
    required this.totalHoldbackPaise,
    required this.isReopened,
    this.reopenedAtEpoch,
    this.reopenedByUserId,
    this.reopeningReason,
    required this.notes,
    required this.createdAtEpoch,
    required this.updatedAtEpoch,
  });

  factory FairClosingSnapshotModel.fromEntity(FairClosingSnapshot entity) {
    return FairClosingSnapshotModel(
      id: entity.id,
      fairId: entity.fairId,
      closedAtEpoch: entity.closedAt.millisecondsSinceEpoch,
      closedByUserId: entity.closedByUserId,
      fairDetailsJson: entity.fairDetailsJson,
      financialMetricsJson: entity.financialMetricsJson,
      inventoryValuationJson: entity.inventoryValuationJson,
      partnerContributionsJson: entity.partnerContributionsJson,
      partnerObligationsJson: entity.partnerObligationsJson,
      profitSharingAgreementJson: entity.profitSharingAgreementJson,
      partnerSettlementsJson: entity.partnerSettlementsJson,
      approvalsJson: entity.approvalsJson,
      unresolvedProvisionalItemsCount: entity.unresolvedProvisionalItemsCount,
      totalHoldbackPaise: entity.totalHoldbackPaise,
      isReopened: entity.isReopened,
      reopenedAtEpoch: entity.reopenedAt?.millisecondsSinceEpoch,
      reopenedByUserId: entity.reopenedByUserId,
      reopeningReason: entity.reopeningReason,
      notes: entity.notes,
      createdAtEpoch: entity.createdAt.millisecondsSinceEpoch,
      updatedAtEpoch: entity.updatedAt.millisecondsSinceEpoch,
    );
  }

  final String id;
  final String fairId;
  final int closedAtEpoch;
  final String closedByUserId;
  final String fairDetailsJson;
  final String financialMetricsJson;
  final String inventoryValuationJson;
  final String partnerContributionsJson;
  final String partnerObligationsJson;
  final String profitSharingAgreementJson;
  final String partnerSettlementsJson;
  final String approvalsJson;
  final int unresolvedProvisionalItemsCount;
  final int totalHoldbackPaise;
  final bool isReopened;
  final int? reopenedAtEpoch;
  final String? reopenedByUserId;
  final String? reopeningReason;
  final String notes;
  final int createdAtEpoch;
  final int updatedAtEpoch;

  FairClosingSnapshot toEntity() {
    return FairClosingSnapshot(
      id: id,
      fairId: fairId,
      closedAt: DateTime.fromMillisecondsSinceEpoch(closedAtEpoch),
      closedByUserId: closedByUserId,
      fairDetailsJson: fairDetailsJson,
      financialMetricsJson: financialMetricsJson,
      inventoryValuationJson: inventoryValuationJson,
      partnerContributionsJson: partnerContributionsJson,
      partnerObligationsJson: partnerObligationsJson,
      profitSharingAgreementJson: profitSharingAgreementJson,
      partnerSettlementsJson: partnerSettlementsJson,
      approvalsJson: approvalsJson,
      unresolvedProvisionalItemsCount: unresolvedProvisionalItemsCount,
      totalHoldbackPaise: totalHoldbackPaise,
      isReopened: isReopened,
      reopenedAt: reopenedAtEpoch != null
          ? DateTime.fromMillisecondsSinceEpoch(reopenedAtEpoch!)
          : null,
      reopenedByUserId: reopenedByUserId,
      reopeningReason: reopeningReason,
      notes: notes,
      createdAt: DateTime.fromMillisecondsSinceEpoch(createdAtEpoch),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(updatedAtEpoch),
    );
  }
}

/// Binary serializer and deserializer for [FairClosingSnapshotModel].
class FairClosingSnapshotAdapter extends TypeAdapter<FairClosingSnapshotModel> {
  @override
  final int typeId = DatabaseConstants.fairClosingSnapshotTypeId;

  @override
  FairClosingSnapshotModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return FairClosingSnapshotModel(
      id: fields[0] as String,
      fairId: fields[1] as String,
      closedAtEpoch: fields[2] as int,
      closedByUserId: fields[3] as String,
      fairDetailsJson: fields[4] as String,
      financialMetricsJson: fields[5] as String,
      inventoryValuationJson: fields[6] as String,
      partnerContributionsJson: fields[7] as String,
      partnerObligationsJson: fields[8] as String,
      profitSharingAgreementJson: fields[9] as String,
      partnerSettlementsJson: fields[10] as String,
      approvalsJson: fields[11] as String? ?? '[]',
      unresolvedProvisionalItemsCount: fields[12] as int? ?? 0,
      totalHoldbackPaise: fields[13] as int? ?? 0,
      isReopened: fields[14] as bool? ?? false,
      reopenedAtEpoch: fields[15] as int?,
      reopenedByUserId: fields[16] as String?,
      reopeningReason: fields[17] as String?,
      notes: fields[18] as String? ?? '',
      createdAtEpoch: fields[19] as int,
      updatedAtEpoch: fields[20] as int,
    );
  }

  @override
  void write(BinaryWriter writer, FairClosingSnapshotModel obj) {
    writer
      ..writeByte(21)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.fairId)
      ..writeByte(2)
      ..write(obj.closedAtEpoch)
      ..writeByte(3)
      ..write(obj.closedByUserId)
      ..writeByte(4)
      ..write(obj.fairDetailsJson)
      ..writeByte(5)
      ..write(obj.financialMetricsJson)
      ..writeByte(6)
      ..write(obj.inventoryValuationJson)
      ..writeByte(7)
      ..write(obj.partnerContributionsJson)
      ..writeByte(8)
      ..write(obj.partnerObligationsJson)
      ..writeByte(9)
      ..write(obj.profitSharingAgreementJson)
      ..writeByte(10)
      ..write(obj.partnerSettlementsJson)
      ..writeByte(11)
      ..write(obj.approvalsJson)
      ..writeByte(12)
      ..write(obj.unresolvedProvisionalItemsCount)
      ..writeByte(13)
      ..write(obj.totalHoldbackPaise)
      ..writeByte(14)
      ..write(obj.isReopened)
      ..writeByte(15)
      ..write(obj.reopenedAtEpoch)
      ..writeByte(16)
      ..write(obj.reopenedByUserId)
      ..writeByte(17)
      ..write(obj.reopeningReason)
      ..writeByte(18)
      ..write(obj.notes)
      ..writeByte(19)
      ..write(obj.createdAtEpoch)
      ..writeByte(20)
      ..write(obj.updatedAtEpoch);
  }
}
