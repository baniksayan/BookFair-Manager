import 'package:hive/hive.dart';

import '../../../../core/database/database_constants.dart';
import '../../domain/entities/provisional_cost_resolution.dart';

/// Hive database model for [ProvisionalCostResolution].
class ProvisionalCostResolutionModel extends HiveObject {
  ProvisionalCostResolutionModel({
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
    required this.notes,
    required this.reconciledAtEpoch,
  });

  factory ProvisionalCostResolutionModel.fromEntity(
    ProvisionalCostResolution entity,
  ) {
    return ProvisionalCostResolutionModel(
      id: entity.id,
      fairId: entity.fairId,
      saleReceiptId: entity.saleReceiptId,
      saleItemId: entity.saleItemId,
      bookId: entity.bookId,
      reconciledQuantity: entity.reconciledQuantity,
      originalEstimatedCostPaise: entity.originalEstimatedCostPaise,
      finalUnitCostPaise: entity.finalUnitCostPaise,
      purchaseBatchId: entity.purchaseBatchId,
      purchaseItemId: entity.purchaseItemId,
      reconciledByUserId: entity.reconciledByUserId,
      notes: entity.notes,
      reconciledAtEpoch: entity.reconciledAt.millisecondsSinceEpoch,
    );
  }

  final String id;
  final String fairId;
  final String saleReceiptId;
  final String saleItemId;
  final String bookId;
  final int reconciledQuantity;
  final int originalEstimatedCostPaise;
  final int finalUnitCostPaise;
  final String purchaseBatchId;
  final String purchaseItemId;
  final String reconciledByUserId;
  final String notes;
  final int reconciledAtEpoch;

  ProvisionalCostResolution toEntity() {
    return ProvisionalCostResolution(
      id: id,
      fairId: fairId,
      saleReceiptId: saleReceiptId,
      saleItemId: saleItemId,
      bookId: bookId,
      reconciledQuantity: reconciledQuantity,
      originalEstimatedCostPaise: originalEstimatedCostPaise,
      finalUnitCostPaise: finalUnitCostPaise,
      purchaseBatchId: purchaseBatchId,
      purchaseItemId: purchaseItemId,
      reconciledByUserId: reconciledByUserId,
      notes: notes,
      reconciledAt: DateTime.fromMillisecondsSinceEpoch(reconciledAtEpoch),
    );
  }
}

/// Binary serializer and deserializer for [ProvisionalCostResolutionModel].
class ProvisionalCostResolutionAdapter
    extends TypeAdapter<ProvisionalCostResolutionModel> {
  @override
  final int typeId = DatabaseConstants.provisionalCostResolutionTypeId;

  @override
  ProvisionalCostResolutionModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return ProvisionalCostResolutionModel(
      id: fields[0] as String,
      fairId: fields[1] as String,
      saleReceiptId: fields[2] as String,
      saleItemId: fields[3] as String,
      bookId: fields[4] as String,
      reconciledQuantity: fields[5] as int,
      originalEstimatedCostPaise: fields[6] as int,
      finalUnitCostPaise: fields[7] as int,
      purchaseBatchId: fields[8] as String,
      purchaseItemId: fields[9] as String,
      reconciledByUserId: fields[10] as String,
      notes: fields[11] as String? ?? '',
      reconciledAtEpoch: fields[12] as int,
    );
  }

  @override
  void write(BinaryWriter writer, ProvisionalCostResolutionModel obj) {
    writer
      ..writeByte(13)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.fairId)
      ..writeByte(2)
      ..write(obj.saleReceiptId)
      ..writeByte(3)
      ..write(obj.saleItemId)
      ..writeByte(4)
      ..write(obj.bookId)
      ..writeByte(5)
      ..write(obj.reconciledQuantity)
      ..writeByte(6)
      ..write(obj.originalEstimatedCostPaise)
      ..writeByte(7)
      ..write(obj.finalUnitCostPaise)
      ..writeByte(8)
      ..write(obj.purchaseBatchId)
      ..writeByte(9)
      ..write(obj.purchaseItemId)
      ..writeByte(10)
      ..write(obj.reconciledByUserId)
      ..writeByte(11)
      ..write(obj.notes)
      ..writeByte(12)
      ..write(obj.reconciledAtEpoch);
  }
}
