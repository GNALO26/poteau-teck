import 'dart:math' as math;

import 'package:hive/hive.dart';

import 'enums.dart';

part 'document_line.g.dart';

/// Un retour partiel sur une ligne.
@HiveType(typeId: 5)
class LineReturn {
  LineReturn({
    this.id = '',
    this.quantity = 0,
    DateTime? date,
    this.userName = '',
  }) : date = date ?? DateTime.now();

  @HiveField(0)
  String id;

  @HiveField(1)
  int quantity;

  @HiveField(2)
  DateTime date;

  @HiveField(3)
  String userName;
}

/// Une ligne de facture ou de devis.
///
/// Trois modes de prix :
/// - [PriceMode.day] : quantité × prix par jour × nombre de jours ;
/// - [PriceMode.unit] : quantité × prix unitaire ;
/// - [PriceMode.fixed] : prix fixe, indépendant de la quantité.
@HiveType(typeId: 3)
class DocumentLine {
  DocumentLine({
    this.id = '',
    this.materialId,
    this.designation = '',
    this.detail,
    this.quantity = 1,
    this.priceMode = PriceMode.day,
    this.unitPrice = 0,
    this.days = 0,
    this.periodLabel,
    this.sold = false,
    List<LineReturn>? returns,
  }) : returns = returns ?? <LineReturn>[];

  @HiveField(0)
  String id;

  /// Matériel lié, ou null pour une prestation libre.
  @HiveField(1)
  String? materialId;

  @HiveField(2)
  String designation;

  @HiveField(3)
  String? detail;

  @HiveField(4)
  int quantity;

  @HiveField(5)
  PriceMode priceMode;

  /// Prix par jour, prix unitaire ou prix fixe selon le mode.
  @HiveField(6)
  int unitPrice;

  /// Nombre de jours, uniquement en mode [PriceMode.day].
  @HiveField(7)
  int days;

  /// Période libre en mode unitaire ou fixe (« 1 mois »).
  @HiveField(8)
  String? periodLabel;

  /// Ligne vendue : sort définitivement du stock, aucun retour attendu.
  @HiveField(9)
  bool sold;

  @HiveField(10)
  List<LineReturn> returns;

  int get amount => switch (priceMode) {
        PriceMode.day => quantity * unitPrice * days,
        PriceMode.unit => quantity * unitPrice,
        PriceMode.fixed => unitPrice,
      };

  int get returnedQuantity {
    return returns.fold<int>(
        0, (int sum, LineReturn item) => sum + item.quantity);
  }

  int get remainingQuantity {
    // Une prestation n'est pas du matériel : aucun retour attendu.
    if (sold || materialId == null) return 0;
    return math.max(0, quantity - returnedQuantity);
  }

  bool get isFullyReturned => sold || remainingQuantity <= 0;

  bool get isPrestation => materialId == null;

  String get periodDisplay {
    if (priceMode == PriceMode.day) return '$days j';
    final String value = (periodLabel ?? '').trim();
    return value.isEmpty ? '–' : value;
  }

  String get priceDisplayLabel => switch (priceMode) {
        PriceMode.day => 'Par jour',
        PriceMode.unit => 'Unitaire',
        PriceMode.fixed => 'Fixe',
      };

  DocumentLine copyWith({
    String? id,
    String? materialId,
    bool clearMaterial = false,
    String? designation,
    String? detail,
    bool clearDetail = false,
    int? quantity,
    PriceMode? priceMode,
    int? unitPrice,
    int? days,
    String? periodLabel,
    bool clearPeriod = false,
    bool? sold,
    List<LineReturn>? returns,
  }) {
    return DocumentLine(
      id: id ?? this.id,
      materialId: clearMaterial ? null : (materialId ?? this.materialId),
      designation: designation ?? this.designation,
      detail: clearDetail ? null : (detail ?? this.detail),
      quantity: quantity ?? this.quantity,
      priceMode: priceMode ?? this.priceMode,
      unitPrice: unitPrice ?? this.unitPrice,
      days: days ?? this.days,
      periodLabel: clearPeriod ? null : (periodLabel ?? this.periodLabel),
      sold: sold ?? this.sold,
      returns: returns ??
          this
              .returns
              .map((LineReturn r) => LineReturn(
                    id: r.id,
                    quantity: r.quantity,
                    date: r.date,
                    userName: r.userName,
                  ))
              .toList(),
    );
  }
}
