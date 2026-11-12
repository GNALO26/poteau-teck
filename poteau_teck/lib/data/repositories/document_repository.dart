import 'package:hive/hive.dart';

import '../models/rental_document.dart';

abstract class DocumentRepository {
  Stream<List<RentalDocument>> watchAll({bool includeDeleted = false});

  List<RentalDocument> getAll({bool includeDeleted = false});

  RentalDocument? findById(String id);

  Future<void> save(RentalDocument document);

  Future<void> softDelete(RentalDocument document);
}

class HiveDocumentRepository implements DocumentRepository {
  HiveDocumentRepository(this._box);

  final Box<RentalDocument> _box;

  @override
  Stream<List<RentalDocument>> watchAll({bool includeDeleted = false}) async* {
    yield getAll(includeDeleted: includeDeleted);
    await for (final _ in _box.watch()) {
      yield getAll(includeDeleted: includeDeleted);
    }
  }

  @override
  List<RentalDocument> getAll({bool includeDeleted = false}) {
    final List<RentalDocument> list = _box.values
        .where((RentalDocument doc) => includeDeleted || !doc.isDeleted)
        .toList();
    list.sort(
      (RentalDocument a, RentalDocument b) =>
          b.createdAt.compareTo(a.createdAt),
    );
    return list;
  }

  @override
  RentalDocument? findById(String id) => _box.get(id);

  @override
  Future<void> save(RentalDocument document) => _box.put(document.id, document);

  @override
  Future<void> softDelete(RentalDocument document) async {
    document.isDeleted = true;
    await _box.put(document.id, document);
  }
}
