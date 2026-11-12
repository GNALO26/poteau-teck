// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'audit_entry.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class AuditEntryAdapter extends TypeAdapter<AuditEntry> {
  @override
  final int typeId = 9;

  @override
  AuditEntry read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return AuditEntry(
      id: fields[0] as String,
      documentId: fields[1] as String,
      at: fields[2] as DateTime?,
      userName: fields[3] as String,
      field: fields[4] as String,
      oldValue: fields[5] as String?,
      newValue: fields[6] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, AuditEntry obj) {
    writer
      ..writeByte(7)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.documentId)
      ..writeByte(2)
      ..write(obj.at)
      ..writeByte(3)
      ..write(obj.userName)
      ..writeByte(4)
      ..write(obj.field)
      ..writeByte(5)
      ..write(obj.oldValue)
      ..writeByte(6)
      ..write(obj.newValue);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuditEntryAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
