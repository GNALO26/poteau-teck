// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'material.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class RentalMaterialAdapter extends TypeAdapter<RentalMaterial> {
  @override
  final int typeId = 1;

  @override
  RentalMaterial read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return RentalMaterial(
      id: fields[0] as String,
      name: fields[1] as String,
      detail: fields[2] as String?,
      totalQuantity: fields[3] as int,
      createdAt: fields[4] as DateTime?,
      isActive: fields[5] as bool,
    );
  }

  @override
  void write(BinaryWriter writer, RentalMaterial obj) {
    writer
      ..writeByte(6)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.name)
      ..writeByte(2)
      ..write(obj.detail)
      ..writeByte(3)
      ..write(obj.totalQuantity)
      ..writeByte(4)
      ..write(obj.createdAt)
      ..writeByte(5)
      ..write(obj.isActive);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RentalMaterialAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
