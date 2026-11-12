import 'package:hive/hive.dart';

import 'enums.dart';

part 'stock_movement.g.dart';

/// Journal des mouvements de stock. La disponibilité est recalculée à
/// partir des documents ; ce journal sert de trace et de secours.
@HiveType(typeId: 10)
class StockMovement {
  StockMovement({
    this.id = '',
    this.materialId = '',
    this.type = StockMovementType.out,
    this.quantity = 0,
    this.documentId,
    this.documentNumber,
    DateTime? date,
    this.userName = '',
  }) : date = date ?? DateTime.now();

  @HiveField(0)
  String id;

  @HiveField(1)
  String materialId;

  @HiveField(2)
  StockMovementType type;

  @HiveField(3)
  int quantity;

  @HiveField(4)
  String? documentId;

  @HiveField(5)
  String? documentNumber;

  @HiveField(6)
  DateTime date;

  @HiveField(7)
  String userName;
}
