import 'package:hive/hive.dart';

part 'material.g.dart';

/// Un matériel louable. Une mesure distincte = un matériel distinct
/// (« Planche de 30 cm » et « Planche de 30 cm — 2 m »).
@HiveType(typeId: 1)
class RentalMaterial {
  RentalMaterial({
    this.id = '',
    this.name = '',
    this.detail,
    this.totalQuantity = 0,
    DateTime? createdAt,
    this.isActive = true,
  }) : createdAt = createdAt ?? DateTime.now();

  @HiveField(0)
  String id;

  @HiveField(1)
  String name;

  /// Précision libre affichée sous la désignation (« 3,20 m ; 3,40 m ; 4,50 m »).
  @HiveField(2)
  String? detail;

  /// Quantité possédée par l'entreprise.
  @HiveField(3)
  int totalQuantity;

  @HiveField(4)
  DateTime createdAt;

  /// Un matériel retiré reste dans l'historique mais n'est plus proposé.
  @HiveField(5)
  bool isActive;

  RentalMaterial copyWith({
    String? id,
    String? name,
    String? detail,
    int? totalQuantity,
    DateTime? createdAt,
    bool? isActive,
    bool clearDetail = false,
  }) {
    return RentalMaterial(
      id: id ?? this.id,
      name: name ?? this.name,
      detail: clearDetail ? null : (detail ?? this.detail),
      totalQuantity: totalQuantity ?? this.totalQuantity,
      createdAt: createdAt ?? this.createdAt,
      isActive: isActive ?? this.isActive,
    );
  }
}
