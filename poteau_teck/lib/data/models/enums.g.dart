// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'enums.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class PriceModeAdapter extends TypeAdapter<PriceMode> {
  @override
  final int typeId = 11;

  @override
  PriceMode read(BinaryReader reader) {
    switch (reader.readByte()) {
      case 0:
        return PriceMode.day;
      case 1:
        return PriceMode.unit;
      case 2:
        return PriceMode.fixed;
      default:
        return PriceMode.day;
    }
  }

  @override
  void write(BinaryWriter writer, PriceMode obj) {
    switch (obj) {
      case PriceMode.day:
        writer.writeByte(0);
        break;
      case PriceMode.unit:
        writer.writeByte(1);
        break;
      case PriceMode.fixed:
        writer.writeByte(2);
        break;
    }
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PriceModeAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class DocumentTypeAdapter extends TypeAdapter<DocumentType> {
  @override
  final int typeId = 12;

  @override
  DocumentType read(BinaryReader reader) {
    switch (reader.readByte()) {
      case 0:
        return DocumentType.invoice;
      case 1:
        return DocumentType.quote;
      default:
        return DocumentType.invoice;
    }
  }

  @override
  void write(BinaryWriter writer, DocumentType obj) {
    switch (obj) {
      case DocumentType.invoice:
        writer.writeByte(0);
        break;
      case DocumentType.quote:
        writer.writeByte(1);
        break;
    }
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DocumentTypeAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class DocumentStatusAdapter extends TypeAdapter<DocumentStatus> {
  @override
  final int typeId = 13;

  @override
  DocumentStatus read(BinaryReader reader) {
    switch (reader.readByte()) {
      case 0:
        return DocumentStatus.open;
      case 1:
        return DocumentStatus.closed;
      default:
        return DocumentStatus.open;
    }
  }

  @override
  void write(BinaryWriter writer, DocumentStatus obj) {
    switch (obj) {
      case DocumentStatus.open:
        writer.writeByte(0);
        break;
      case DocumentStatus.closed:
        writer.writeByte(1);
        break;
    }
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DocumentStatusAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class ClientTypeAdapter extends TypeAdapter<ClientType> {
  @override
  final int typeId = 14;

  @override
  ClientType read(BinaryReader reader) {
    switch (reader.readByte()) {
      case 0:
        return ClientType.individual;
      case 1:
        return ClientType.company;
      default:
        return ClientType.individual;
    }
  }

  @override
  void write(BinaryWriter writer, ClientType obj) {
    switch (obj) {
      case ClientType.individual:
        writer.writeByte(0);
        break;
      case ClientType.company:
        writer.writeByte(1);
        break;
    }
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ClientTypeAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class UserRoleAdapter extends TypeAdapter<UserRole> {
  @override
  final int typeId = 15;

  @override
  UserRole read(BinaryReader reader) {
    switch (reader.readByte()) {
      case 0:
        return UserRole.owner;
      case 1:
        return UserRole.employee;
      default:
        return UserRole.owner;
    }
  }

  @override
  void write(BinaryWriter writer, UserRole obj) {
    switch (obj) {
      case UserRole.owner:
        writer.writeByte(0);
        break;
      case UserRole.employee:
        writer.writeByte(1);
        break;
    }
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UserRoleAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class StockMovementTypeAdapter extends TypeAdapter<StockMovementType> {
  @override
  final int typeId = 16;

  @override
  StockMovementType read(BinaryReader reader) {
    switch (reader.readByte()) {
      case 0:
        return StockMovementType.out;
      case 1:
        return StockMovementType.returned;
      case 2:
        return StockMovementType.sale;
      case 3:
        return StockMovementType.adjustment;
      default:
        return StockMovementType.out;
    }
  }

  @override
  void write(BinaryWriter writer, StockMovementType obj) {
    switch (obj) {
      case StockMovementType.out:
        writer.writeByte(0);
        break;
      case StockMovementType.returned:
        writer.writeByte(1);
        break;
      case StockMovementType.sale:
        writer.writeByte(2);
        break;
      case StockMovementType.adjustment:
        writer.writeByte(3);
        break;
    }
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StockMovementTypeAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
