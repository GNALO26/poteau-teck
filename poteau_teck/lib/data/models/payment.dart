import 'package:hive/hive.dart';

part 'payment.g.dart';

/// Un encaissement, avec sa propre date (paiements en plusieurs fois).
@HiveType(typeId: 4)
class Payment {
  Payment({
    this.id = '',
    this.amount = 0,
    DateTime? date,
    this.userName = '',
  }) : date = date ?? DateTime.now();

  @HiveField(0)
  String id;

  @HiveField(1)
  int amount;

  @HiveField(2)
  DateTime date;

  @HiveField(3)
  String userName;
}
