// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'company_settings.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class CompanySettingsAdapter extends TypeAdapter<CompanySettings> {
  @override
  final int typeId = 0;

  @override
  CompanySettings read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return CompanySettings(
      name: fields[0] as String,
      activities: fields[1] as String,
      address: fields[2] as String,
      phone1: fields[3] as String,
      phone2: fields[4] as String,
      email: fields[5] as String,
      rccm: fields[6] as String,
      ifu: fields[7] as String,
      footerText: fields[8] as String,
      contractText: fields[9] as String,
      logoBytes: fields[10] as Uint8List?,
      logoFileName: fields[11] as String?,
      accentColorValue: fields[12] as int,
      ownerName: fields[13] as String,
      employeeName: fields[14] as String,
      facNext: fields[15] as int,
      devNext: fields[16] as int,
      updatedAt: fields[17] as DateTime?,
    );
  }

  @override
  void write(BinaryWriter writer, CompanySettings obj) {
    writer
      ..writeByte(18)
      ..writeByte(0)
      ..write(obj.name)
      ..writeByte(1)
      ..write(obj.activities)
      ..writeByte(2)
      ..write(obj.address)
      ..writeByte(3)
      ..write(obj.phone1)
      ..writeByte(4)
      ..write(obj.phone2)
      ..writeByte(5)
      ..write(obj.email)
      ..writeByte(6)
      ..write(obj.rccm)
      ..writeByte(7)
      ..write(obj.ifu)
      ..writeByte(8)
      ..write(obj.footerText)
      ..writeByte(9)
      ..write(obj.contractText)
      ..writeByte(10)
      ..write(obj.logoBytes)
      ..writeByte(11)
      ..write(obj.logoFileName)
      ..writeByte(12)
      ..write(obj.accentColorValue)
      ..writeByte(13)
      ..write(obj.ownerName)
      ..writeByte(14)
      ..write(obj.employeeName)
      ..writeByte(15)
      ..write(obj.facNext)
      ..writeByte(16)
      ..write(obj.devNext)
      ..writeByte(17)
      ..write(obj.updatedAt);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CompanySettingsAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
