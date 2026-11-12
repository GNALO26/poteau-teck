import 'package:hive/hive.dart';

import '../models/stock_movement.dart';

abstract class StockMovementRepository {
  Future<void> add(StockMovement movement);

  Future<void> addAll(List<StockMovement> movements);

  List<StockMovement> getAll();

  Stream<List<StockMovement>> watchAll();
}

class HiveStockMovementRepository implements StockMovementRepository {
  HiveStockMovementRepository(this._box);

  final Box<StockMovement> _box;

  @override
  Future<void> add(StockMovement movement) => _box.put(movement.id, movement);

  @override
  Future<void> addAll(List<StockMovement> movements) async {
    if (movements.isEmpty) return;
    await _box.putAll(<String, StockMovement>{
      for (final StockMovement movement in movements) movement.id: movement,
    });
  }

  @override
  List<StockMovement> getAll() {
    final List<StockMovement> list = _box.values.toList();
    list.sort((StockMovement a, StockMovement b) => b.date.compareTo(a.date));
    return list;
  }

  @override
  Stream<List<StockMovement>> watchAll() async* {
    yield getAll();
    await for (final _ in _box.watch()) {
      yield getAll();
    }
  }
}
