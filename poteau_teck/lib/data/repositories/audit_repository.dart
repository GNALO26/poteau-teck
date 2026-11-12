import 'package:hive/hive.dart';

import '../models/audit_entry.dart';

abstract class AuditRepository {
  Future<void> add(AuditEntry entry);

  Stream<List<AuditEntry>> watchForDocument(String documentId);

  List<AuditEntry> forDocument(String documentId);

  List<AuditEntry> getAll();
}

class HiveAuditRepository implements AuditRepository {
  HiveAuditRepository(this._box);

  final Box<AuditEntry> _box;

  @override
  Future<void> add(AuditEntry entry) => _box.put(entry.id, entry);

  @override
  Stream<List<AuditEntry>> watchForDocument(String documentId) async* {
    yield forDocument(documentId);
    await for (final _ in _box.watch()) {
      yield forDocument(documentId);
    }
  }

  @override
  List<AuditEntry> forDocument(String documentId) {
    final List<AuditEntry> list = _box.values
        .where((AuditEntry entry) => entry.documentId == documentId)
        .toList();
    list.sort((AuditEntry a, AuditEntry b) => b.at.compareTo(a.at));
    return list;
  }

  @override
  List<AuditEntry> getAll() {
    final List<AuditEntry> list = _box.values.toList();
    list.sort((AuditEntry a, AuditEntry b) => b.at.compareTo(a.at));
    return list;
  }
}
