import 'dart:convert';

import 'package:hive/hive.dart';

import '../../../../core/database/database_constants.dart';
import '../../domain/entities/profit_sharing_agreement.dart';

/// Hive database model for [ProfitSharingAgreement].
class ProfitSharingAgreementModel extends HiveObject {
  ProfitSharingAgreementModel({
    required this.id,
    required this.fairId,
    required this.method,
    required this.partnerSharesJson,
    required this.partnerWeightsJson,
    required this.effectiveDateEpoch,
    required this.approvedByPartnerIds,
    required this.isFinalized,
    required this.notes,
    required this.version,
    required this.createdAtEpoch,
    required this.updatedAtEpoch,
  });

  factory ProfitSharingAgreementModel.fromEntity(
    ProfitSharingAgreement entity,
  ) {
    return ProfitSharingAgreementModel(
      id: entity.id,
      fairId: entity.fairId,
      method: entity.method.name,
      partnerSharesJson: jsonEncode(entity.partnerShares),
      partnerWeightsJson: jsonEncode(entity.partnerWeights),
      effectiveDateEpoch: entity.effectiveDate.millisecondsSinceEpoch,
      approvedByPartnerIds: entity.approvedByPartnerIds,
      isFinalized: entity.isFinalized,
      notes: entity.notes,
      version: entity.version,
      createdAtEpoch: entity.createdAt.millisecondsSinceEpoch,
      updatedAtEpoch: entity.updatedAt.millisecondsSinceEpoch,
    );
  }

  final String id;
  final String fairId;
  final String method;
  final String partnerSharesJson;
  final String partnerWeightsJson;
  final int effectiveDateEpoch;
  final List<String> approvedByPartnerIds;
  final bool isFinalized;
  final String notes;
  final int version;
  final int createdAtEpoch;
  final int updatedAtEpoch;

  ProfitSharingAgreement toEntity() {
    Map<String, double> shares = {};
    try {
      final decoded = jsonDecode(partnerSharesJson) as Map<String, dynamic>;
      shares = decoded.map(
        (key, value) => MapEntry(key, (value as num).toDouble()),
      );
    } catch (_) {}

    Map<String, int> weights = {};
    try {
      final decoded = jsonDecode(partnerWeightsJson) as Map<String, dynamic>;
      weights = decoded.map(
        (key, value) => MapEntry(key, (value as num).toInt()),
      );
    } catch (_) {}

    return ProfitSharingAgreement(
      id: id,
      fairId: fairId,
      method: ProfitSharingMethod.fromString(method),
      partnerShares: shares,
      partnerWeights: weights,
      effectiveDate: DateTime.fromMillisecondsSinceEpoch(effectiveDateEpoch),
      approvedByPartnerIds: approvedByPartnerIds,
      isFinalized: isFinalized,
      notes: notes,
      version: version,
      createdAt: DateTime.fromMillisecondsSinceEpoch(createdAtEpoch),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(updatedAtEpoch),
    );
  }
}

/// Binary serializer and deserializer for [ProfitSharingAgreementModel].
class ProfitSharingAgreementAdapter
    extends TypeAdapter<ProfitSharingAgreementModel> {
  @override
  final int typeId = DatabaseConstants.profitSharingAgreementTypeId;

  @override
  ProfitSharingAgreementModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return ProfitSharingAgreementModel(
      id: fields[0] as String,
      fairId: fields[1] as String,
      method: fields[2] as String,
      partnerSharesJson: fields[3] as String,
      partnerWeightsJson: fields[4] as String? ?? '{}',
      effectiveDateEpoch: fields[5] as int,
      approvedByPartnerIds: (fields[6] as List?)?.cast<String>() ?? [],
      isFinalized: fields[7] as bool? ?? false,
      notes: fields[8] as String? ?? '',
      version: fields[9] as int? ?? 1,
      createdAtEpoch: fields[10] as int,
      updatedAtEpoch: fields[11] as int,
    );
  }

  @override
  void write(BinaryWriter writer, ProfitSharingAgreementModel obj) {
    writer
      ..writeByte(12)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.fairId)
      ..writeByte(2)
      ..write(obj.method)
      ..writeByte(3)
      ..write(obj.partnerSharesJson)
      ..writeByte(4)
      ..write(obj.partnerWeightsJson)
      ..writeByte(5)
      ..write(obj.effectiveDateEpoch)
      ..writeByte(6)
      ..write(obj.approvedByPartnerIds)
      ..writeByte(7)
      ..write(obj.isFinalized)
      ..writeByte(8)
      ..write(obj.notes)
      ..writeByte(9)
      ..write(obj.version)
      ..writeByte(10)
      ..write(obj.createdAtEpoch)
      ..writeByte(11)
      ..write(obj.updatedAtEpoch);
  }
}
