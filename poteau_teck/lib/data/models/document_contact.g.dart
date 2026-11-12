// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'document_contact.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class DocumentContactAdapter extends TypeAdapter<DocumentContact> {
  @override
  final int typeId = 6;

  @override
  DocumentContact read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return DocumentContact(
      role: fields[0] as String,
      name: fields[1] as String,
      phone: fields[2] as String,
    );
  }

  @override
  void write(BinaryWriter writer, DocumentContact obj) {
    writer
      ..writeByte(3)
      ..writeByte(0)
      ..write(obj.role)
      ..writeByte(1)
      ..write(obj.name)
      ..writeByte(2)
      ..write(obj.phone);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DocumentContactAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
