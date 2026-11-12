import 'package:hive/hive.dart';

import '../models/material.dart';

abstract class MaterialRepository {
  Stream<List<RentalMaterial>> watchAll({bool includeInactive = false});

  List<RentalMaterial> getAll({bool includeInactive = false});

  RentalMaterial? findById(String id);

  Future<void> save(RentalMaterial material);

  Future<void> delete(String id);
}

class HiveMaterialRepository implements MaterialRepository {
  HiveMaterialRepository(this._box);

  final Box<RentalMaterial> _box;

  @override
  Stream<List<RentalMaterial>> watchAll({bool includeInactive = false}) async* {
    yield getAll(includeInactive: includeInactive);
    await for (final _ in _box.watch()) {
      yield getAll(includeInactive: includeInactive);
    }
  }

  @override
  List<RentalMaterial> getAll({bool includeInactive = false}) {
    final List<RentalMaterial> list = _box.values
        .where(
            (RentalMaterial material) => includeInactive || material.isActive)
        .toList();
    list.sort(
      (RentalMaterial a, RentalMaterial b) =>
          a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    return list;
  }

  @override
  RentalMaterial? findById(String id) => _box.get(id);

  @override
  Future<void> save(RentalMaterial material) => _box.put(material.id, material);

  @override
  Future<void> delete(String id) => _box.delete(id);
}
