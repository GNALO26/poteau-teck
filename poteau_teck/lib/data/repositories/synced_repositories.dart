import '../models/audit_entry.dart';
import '../models/client.dart';
import '../models/company_settings.dart';
import '../models/material.dart';
import '../models/note.dart';
import '../models/rental_document.dart';
import '../models/stock_movement.dart';
import '../sync/sync_serializer.dart';
import '../sync/sync_tracker.dart';
import 'audit_repository.dart';
import 'client_repository.dart';
import 'document_repository.dart';
import 'material_repository.dart';
import 'note_repository.dart';
import 'settings_repository.dart';
import 'stock_movement_repository.dart';

/// Décorateurs qui enregistrent chaque écriture locale dans l'outbox.
///
/// Les lectures sont simplement déléguées aux dépôts Hive.
class SyncedMaterialRepository implements MaterialRepository {
  SyncedMaterialRepository(this._inner, this._tracker);

  final MaterialRepository _inner;
  final SyncTracker _tracker;

  @override
  Stream<List<RentalMaterial>> watchAll({bool includeInactive = false}) =>
      _inner.watchAll(includeInactive: includeInactive);

  @override
  List<RentalMaterial> getAll({bool includeInactive = false}) =>
      _inner.getAll(includeInactive: includeInactive);

  @override
  RentalMaterial? findById(String id) => _inner.findById(id);

  @override
  Future<void> save(RentalMaterial material) async {
    await _inner.save(material);
    try {
      await _tracker.trackEntity(
        'material',
        material.id,
        SyncSerializer.material(material),
      );
    } catch (_) {
      // La synchronisation ne doit jamais bloquer une écriture locale.
    }
  }

  @override
  Future<void> delete(String id) async {
    await _inner.delete(id);
    try {
      await _tracker.trackDelete('material', id);
    } catch (_) {}
  }
}

class SyncedClientRepository implements ClientRepository {
  SyncedClientRepository(this._inner, this._tracker);

  final ClientRepository _inner;
  final SyncTracker _tracker;

  @override
  Stream<List<Client>> watchAll() => _inner.watchAll();

  @override
  List<Client> getAll() => _inner.getAll();

  @override
  Client? findById(String id) => _inner.findById(id);

  @override
  Future<void> save(Client client) async {
    await _inner.save(client);
    try {
      await _tracker.trackEntity(
        'client',
        client.id,
        SyncSerializer.client(client),
        updatedAt: SyncSerializer.instant(client.updatedAt),
      );
    } catch (_) {}
  }

  @override
  Future<void> delete(String id) async {
    await _inner.delete(id);
    try {
      await _tracker.trackDelete('client', id);
    } catch (_) {}
  }
}

class SyncedNoteRepository implements NoteRepository {
  SyncedNoteRepository(this._inner, this._tracker);

  final NoteRepository _inner;
  final SyncTracker _tracker;

  @override
  Stream<List<Note>> watchAll() => _inner.watchAll();

  @override
  List<Note> getAll() => _inner.getAll();

  @override
  Future<void> save(Note note) async {
    await _inner.save(note);
    try {
      await _tracker.trackEntity(
        'note',
        note.id,
        SyncSerializer.note(note),
        updatedAt: SyncSerializer.instant(note.createdAt),
      );
    } catch (_) {}
  }

  @override
  Future<void> delete(String id) async {
    await _inner.delete(id);
    try {
      await _tracker.trackDelete('note', id);
    } catch (_) {}
  }
}

class SyncedDocumentRepository implements DocumentRepository {
  SyncedDocumentRepository(this._inner, this._tracker);

  final DocumentRepository _inner;
  final SyncTracker _tracker;

  @override
  Stream<List<RentalDocument>> watchAll({bool includeDeleted = false}) =>
      _inner.watchAll(includeDeleted: includeDeleted);

  @override
  List<RentalDocument> getAll({bool includeDeleted = false}) =>
      _inner.getAll(includeDeleted: includeDeleted);

  @override
  RentalDocument? findById(String id) => _inner.findById(id);

  @override
  Future<void> save(RentalDocument document) async {
    await _inner.save(document);
    try {
      await _tracker.trackEntity(
        'document',
        document.id,
        SyncSerializer.document(document),
      );
    } catch (_) {}
  }

  @override
  Future<void> softDelete(RentalDocument document) async {
    await _inner.softDelete(document);
    try {
      await _tracker.trackEntity(
        'document',
        document.id,
        SyncSerializer.document(document),
      );
    } catch (_) {}
  }
}

class SyncedSettingsRepository implements SettingsRepository {
  SyncedSettingsRepository(this._inner, this._tracker);

  final SettingsRepository _inner;
  final SyncTracker _tracker;

  @override
  CompanySettings current() => _inner.current();

  @override
  Stream<CompanySettings> watch() => _inner.watch();

  @override
  Future<void> save(CompanySettings settings) async {
    await _inner.save(settings);
    try {
      await _tracker.trackEntity(
        'settings',
        '1',
        SyncSerializer.settings(settings),
        updatedAt: SyncSerializer.instant(settings.updatedAt),
      );
    } catch (_) {}
  }
}

class SyncedAuditRepository implements AuditRepository {
  SyncedAuditRepository(this._inner, this._tracker);

  final AuditRepository _inner;
  final SyncTracker _tracker;

  @override
  Future<void> add(AuditEntry entry) async {
    await _inner.add(entry);
    try {
      await _tracker.trackAppend(
        'audit_entry',
        entry.id,
        SyncSerializer.auditEntry(entry),
        updatedAt: SyncSerializer.instant(entry.at),
      );
    } catch (_) {}
  }

  @override
  Stream<List<AuditEntry>> watchForDocument(String documentId) =>
      _inner.watchForDocument(documentId);

  @override
  List<AuditEntry> forDocument(String documentId) =>
      _inner.forDocument(documentId);

  @override
  List<AuditEntry> getAll() => _inner.getAll();
}

class SyncedStockMovementRepository implements StockMovementRepository {
  SyncedStockMovementRepository(this._inner, this._tracker);

  final StockMovementRepository _inner;
  final SyncTracker _tracker;

  @override
  Future<void> add(StockMovement movement) async {
    await _inner.add(movement);
    try {
      await _tracker.trackAppend(
        'stock_movement',
        movement.id,
        SyncSerializer.stockMovement(movement),
        updatedAt: SyncSerializer.instant(movement.date),
      );
    } catch (_) {}
  }

  @override
  Future<void> addAll(List<StockMovement> movements) async {
    await _inner.addAll(movements);
    for (final StockMovement movement in movements) {
      try {
        await _tracker.trackAppend(
          'stock_movement',
          movement.id,
          SyncSerializer.stockMovement(movement),
          updatedAt: SyncSerializer.instant(movement.date),
        );
      } catch (_) {}
    }
  }

  @override
  List<StockMovement> getAll() => _inner.getAll();

  @override
  Stream<List<StockMovement>> watchAll() => _inner.watchAll();
}
