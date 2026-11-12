// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'rental_document.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class RentalDocumentAdapter extends TypeAdapter<RentalDocument> {
  @override
  final int typeId = 7;

  @override
  RentalDocument read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return RentalDocument(
      id: fields[0] as String,
      type: fields[1] as DocumentType,
      number: fields[2] as String,
      clientId: fields[3] as String?,
      clientName: fields[4] as String,
      clientType: fields[5] as ClientType,
      clientIfu: fields[6] as String?,
      clientPhone: fields[7] as String?,
      clientWhatsapp: fields[8] as String?,
      site: fields[9] as String?,
      departureDate: fields[10] as DateTime?,
      plannedReturnDate: fields[11] as DateTime?,
      slabDate: fields[12] as DateTime?,
      transport: fields[13] as String?,
      contractEnabled: fields[14] as bool,
      contractText: fields[15] as String?,
      otherInfo: fields[16] as String?,
      deposit: fields[17] as int,
      discount: fields[18] as int,
      status: fields[19] as DocumentStatus,
      validUntil: fields[20] as DateTime?,
      originDocumentId: fields[21] as String?,
      createdBy: fields[22] as String,
      createdAt: fields[23] as DateTime?,
      closedAt: fields[24] as DateTime?,
      isDeleted: fields[25] as bool,
      stockToVerify: fields[26] as bool,
      contacts: (fields[27] as List?)?.cast<DocumentContact>(),
      lines: (fields[28] as List?)?.cast<DocumentLine>(),
      payments: (fields[29] as List?)?.cast<Payment>(),
    );
  }

  @override
  void write(BinaryWriter writer, RentalDocument obj) {
    writer
      ..writeByte(30)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.type)
      ..writeByte(2)
      ..write(obj.number)
      ..writeByte(3)
      ..write(obj.clientId)
      ..writeByte(4)
      ..write(obj.clientName)
      ..writeByte(5)
      ..write(obj.clientType)
      ..writeByte(6)
      ..write(obj.clientIfu)
      ..writeByte(7)
      ..write(obj.clientPhone)
      ..writeByte(8)
      ..write(obj.clientWhatsapp)
      ..writeByte(9)
      ..write(obj.site)
      ..writeByte(10)
      ..write(obj.departureDate)
      ..writeByte(11)
      ..write(obj.plannedReturnDate)
      ..writeByte(12)
      ..write(obj.slabDate)
      ..writeByte(13)
      ..write(obj.transport)
      ..writeByte(14)
      ..write(obj.contractEnabled)
      ..writeByte(15)
      ..write(obj.contractText)
      ..writeByte(16)
      ..write(obj.otherInfo)
      ..writeByte(17)
      ..write(obj.deposit)
      ..writeByte(18)
      ..write(obj.discount)
      ..writeByte(19)
      ..write(obj.status)
      ..writeByte(20)
      ..write(obj.validUntil)
      ..writeByte(21)
      ..write(obj.originDocumentId)
      ..writeByte(22)
      ..write(obj.createdBy)
      ..writeByte(23)
      ..write(obj.createdAt)
      ..writeByte(24)
      ..write(obj.closedAt)
      ..writeByte(25)
      ..write(obj.isDeleted)
      ..writeByte(26)
      ..write(obj.stockToVerify)
      ..writeByte(27)
      ..write(obj.contacts)
      ..writeByte(28)
      ..write(obj.lines)
      ..writeByte(29)
      ..write(obj.payments);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RentalDocumentAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
