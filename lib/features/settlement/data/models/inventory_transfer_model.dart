import 'dart:convert';

import 'package:hive/hive.dart';

import '../../../../core/database/database_constants.dart';
import '../../domain/entities/inventory_transfer.dart';

/// Hive database model for [InventoryTransfer].
class InventoryTransferModel extends HiveObject {
  InventoryTransferModel({
    required this.id,
    required this.sourceFairId,
    required this.destinationFairId,
    required this.transferDateEpoch,
    required this.responsiblePartnerId,
    required this.status,
    required this.itemsJson,
    required this.notes,
    this.approvedByPartnerId,
    required this.sourceMovementIds,
    required this.destinationMovementIds,
    required this.createdAtEpoch,
    required this.updatedAtEpoch,
  });

  factory InventoryTransferModel.fromEntity(InventoryTransfer entity) {
    return InventoryTransferModel(
      id: entity.id,
      sourceFairId: entity.sourceFairId,
      destinationFairId: entity.destinationFairId,
      transferDateEpoch: entity.transferDate.millisecondsSinceEpoch,
      responsiblePartnerId: entity.responsiblePartnerId,
      status: entity.status.name,
      itemsJson: entity.itemsJson,
      notes: entity.notes,
      approvedByPartnerId: entity.approvedByPartnerId,
      sourceMovementIds: entity.sourceMovementIds,
      destinationMovementIds: entity.destinationMovementIds,
      createdAtEpoch: entity.createdAt.millisecondsSinceEpoch,
      updatedAtEpoch: entity.updatedAt.millisecondsSinceEpoch,
    );
  }

  final String id;
  final String sourceFairId;
  final String destinationFairId;
  final int transferDateEpoch;
  final String responsiblePartnerId;
  final String status;
  final String itemsJson;
  final String notes;
  final String? approvedByPartnerId;
  final List<String> sourceMovementIds;
  final List<String> destinationMovementIds;
  final int createdAtEpoch;
  final int updatedAtEpoch;

  InventoryTransfer toEntity() {
    List<TransferItem> parsedItems = [];
    try {
      final decoded = jsonDecode(itemsJson) as List<dynamic>;
      parsedItems = decoded
          .map((item) => TransferItem.fromMap(item as Map<String, dynamic>))
          .toList();
    } catch (_) {}

    return InventoryTransfer(
      id: id,
      sourceFairId: sourceFairId,
      destinationFairId: destinationFairId,
      transferDate: DateTime.fromMillisecondsSinceEpoch(transferDateEpoch),
      responsiblePartnerId: responsiblePartnerId,
      items: parsedItems,
      status: TransferStatus.fromString(status),
      notes: notes,
      approvedByPartnerId: approvedByPartnerId,
      sourceMovementIds: sourceMovementIds,
      destinationMovementIds: destinationMovementIds,
      createdAt: DateTime.fromMillisecondsSinceEpoch(createdAtEpoch),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(updatedAtEpoch),
    );
  }
}

/// Binary serializer and deserializer for [InventoryTransferModel].
class InventoryTransferAdapter extends TypeAdapter<InventoryTransferModel> {
  @override
  final int typeId = DatabaseConstants.inventoryTransferTypeId;

  @override
  InventoryTransferModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return InventoryTransferModel(
      id: fields[0] as String,
      sourceFairId: fields[1] as String,
      destinationFairId: fields[2] as String,
      transferDateEpoch: fields[3] as int,
      responsiblePartnerId: fields[4] as String,
      status: fields[5] as String? ?? 'completed',
      itemsJson: fields[6] as String? ?? '[]',
      notes: fields[7] as String? ?? '',
      approvedByPartnerId: fields[8] as String?,
      sourceMovementIds: (fields[9] as List?)?.cast<String>() ?? [],
      destinationMovementIds: (fields[10] as List?)?.cast<String>() ?? [],
      createdAtEpoch: fields[11] as int,
      updatedAtEpoch: fields[12] as int,
    );
  }

  @override
  void write(BinaryWriter writer, InventoryTransferModel obj) {
    writer
      ..writeByte(13)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.sourceFairId)
      ..writeByte(2)
      ..write(obj.destinationFairId)
      ..writeByte(3)
      ..write(obj.transferDateEpoch)
      ..writeByte(4)
      ..write(obj.responsiblePartnerId)
      ..writeByte(5)
      ..write(obj.status)
      ..writeByte(6)
      ..write(obj.itemsJson)
      ..writeByte(7)
      ..write(obj.notes)
      ..writeByte(8)
      ..write(obj.approvedByPartnerId)
      ..writeByte(9)
      ..write(obj.sourceMovementIds)
      ..writeByte(10)
      ..write(obj.destinationMovementIds)
      ..writeByte(11)
      ..write(obj.createdAtEpoch)
      ..writeByte(12)
      ..write(obj.updatedAtEpoch);
  }
}
