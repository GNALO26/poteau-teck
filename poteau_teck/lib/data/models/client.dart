import 'package:hive/hive.dart';

import 'enums.dart';

part 'client.g.dart';

/// Un client de l'entreprise. Les documents gardent une copie de ses
/// coordonnées, afin qu'une modification ultérieure ne change pas une
/// facture déjà remise.
@HiveType(typeId: 2)
class Client {
  Client({
    this.id = '',
    this.type = ClientType.individual,
    this.name = '',
    this.ifu,
    this.phone,
    this.whatsapp,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  @HiveField(0)
  String id;

  @HiveField(1)
  ClientType type;

  @HiveField(2)
  String name;

  @HiveField(3)
  String? ifu;

  @HiveField(4)
  String? phone;

  @HiveField(5)
  String? whatsapp;

  @HiveField(6)
  DateTime createdAt;

  @HiveField(7)
  DateTime updatedAt;

  String get displayName =>
      name.trim().isEmpty ? 'Client sans nom' : name.trim();

  String? get preferredPhone {
    final String p = (phone ?? '').trim();
    if (p.isNotEmpty) return p;
    final String w = (whatsapp ?? '').trim();
    if (w.isNotEmpty) return w;
    return null;
  }

  Client copyWith({
    String? id,
    ClientType? type,
    String? name,
    String? ifu,
    String? phone,
    String? whatsapp,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Client(
      id: id ?? this.id,
      type: type ?? this.type,
      name: name ?? this.name,
      ifu: ifu ?? this.ifu,
      phone: phone ?? this.phone,
      whatsapp: whatsapp ?? this.whatsapp,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
