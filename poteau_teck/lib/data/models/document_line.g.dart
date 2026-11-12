// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'document_line.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class LineReturnAdapter extends TypeAdapter<LineReturn> {
  @override
  final int typeId = 5;

  @override
  LineReturn read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return LineReturn(
      id: fields[0] as String,
      quantity: fields[1] as int,
      date: fields[2] as DateTime?,
      userName: fields[3] as String,
    );
  }

  @override
  void write(BinaryWriter writer, LineReturn obj) {
    writer
      ..writeByte(4)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.quantity)
      ..writeByte(2)
      ..write(obj.date)
      ..writeByte(3)
      ..write(obj.userName);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LineReturnAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class DocumentLineAdapter extends TypeAdapter<DocumentLine> {
  @override
  final int typeId = 3;

  @override
  DocumentLine read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return DocumentLine(
      id: fields[0] as String,
      materialId: fields[1] as String?,
      designation: fields[2] as String,
      detail: fields[3] as String?,
      quantity: fields[4] as int,
      priceMode: fields[5] as PriceMode,
      unitPrice: fields[6] as int,
      days: fields[7] as int,
      periodLabel: fields[8] as String?,
      sold: fields[9] as bool,
      returns: (fields[10] as List?)?.cast<LineReturn>(),
    );
  }

  @override
  void write(BinaryWriter writer, DocumentLine obj) {
    writer
      ..writeByte(11)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.materialId)
      ..writeByte(2)
      ..write(obj.designation)
      ..writeByte(3)
      ..write(obj.detail)
      ..writeByte(4)
      ..write(obj.quantity)
      ..writeByte(5)
      ..write(obj.priceMode)
      ..writeByte(6)
      ..write(obj.unitPrice)
      ..writeByte(7)
      ..write(obj.days)
      ..writeByte(8)
      ..write(obj.periodLabel)
      ..writeByte(9)
      ..write(obj.sold)
      ..writeByte(10)
      ..write(obj.returns);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DocumentLineAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
