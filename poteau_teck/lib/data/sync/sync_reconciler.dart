import '../models/audit_entry.dart';
import '../models/client.dart';
import '../models/company_settings.dart';
import '../models/material.dart';
import '../models/note.dart';
import '../models/rental_document.dart';
import '../models/stock_movement.dart';
import '../services/storage_service.dart';
import 'sync_serializer.dart';
import 'sync_session.dart';
import 'sync_store.dart';
import 'sync_tracker.dart';

/// Prépare la première synchronisation et rattrape une écriture locale dont
/// l'outbox aurait été perdue.
class SyncReconciler {
  SyncReconciler({
    required SyncStore store,
    required StorageService storage,
    required SyncTracker tracker,
  })  : _store = store,
        _storage = storage,
        _tracker = tracker;

  final SyncStore _store;
  final StorageService _storage;
  final SyncTracker _tracker;

  bool _reconciled = false;

  Future<void> ensureInitialized() async {
    if (_store.initialized) {
      if (!_reconciled) {
        await _reconcileExisting();
        _reconciled = true;
      }
      return;
    }

    if (SyncSession.role == 'owner') {
      if (_store.bootstrapMode) {
        final CompanySettings settings =
            _storage.settings.get('company') ?? CompanySettings();

        await _tracker.trackEntity(
          'settings',
          '1',
          SyncSerializer.settings(settings),
          updatedAt: SyncSerializer.instant(settings.updatedAt),
        );
      }

      for (final RentalMaterial material in _storage.materials.values) {
        await _tracker.trackEntity(
          'material',
          material.id,
          SyncSerializer.material(material),
          updatedAt: SyncSerializer.instant(material.createdAt),
        );
      }
    }

    for (final Client client in _storage.clients.values) {
      await _tracker.trackEntity(
        'client',
        client.id,
        SyncSerializer.client(client),
        updatedAt: SyncSerializer.instant(client.updatedAt),
      );
    }

    for (final Note note in _storage.notes.values) {
      await _tracker.trackEntity(
        'note',
        note.id,
        SyncSerializer.note(note),
        updatedAt: SyncSerializer.instant(note.createdAt),
      );
    }

    for (final RentalDocument document in _storage.documents.values) {
      await _tracker.trackEntity(
        'document',
        document.id,
        SyncSerializer.document(document),
        updatedAt: SyncSerializer.instant(
          document.closedAt ?? document.createdAt,
        ),
      );
    }

    for (final AuditEntry entry in _storage.audit.values) {
      await _tracker.trackAppend(
        'audit_entry',
        entry.id,
        SyncSerializer.auditEntry(entry),
        updatedAt: SyncSerializer.instant(entry.at),
      );
    }

    for (final StockMovement movement in _storage.movements.values) {
      await _tracker.trackAppend(
        'stock_movement',
        movement.id,
        SyncSerializer.stockMovement(movement),
        updatedAt: SyncSerializer.instant(movement.date),
      );
    }

    await _store.markInitialized();
    _reconciled = true;
  }

  Future<void> _reconcileExisting() async {
    if (SyncSession.role == 'owner') {
      if (_store.bootstrapMode) {
        final CompanySettings settings =
            _storage.settings.get('company') ?? CompanySettings();

        await _tracker.trackEntity(
          'settings',
          '1',
          SyncSerializer.settings(settings),
          updatedAt: SyncSerializer.instant(settings.updatedAt),
        );
      }

      for (final RentalMaterial material in _storage.materials.values) {
        await _tracker.trackEntity(
          'material',
          material.id,
          SyncSerializer.material(material),
          updatedAt: SyncSerializer.instant(material.createdAt),
        );
      }
    }

    for (final Client client in _storage.clients.values) {
      await _tracker.trackEntity(
        'client',
        client.id,
        SyncSerializer.client(client),
        updatedAt: SyncSerializer.instant(client.updatedAt),
      );
    }

    for (final Note note in _storage.notes.values) {
      await _tracker.trackEntity(
        'note',
        note.id,
        SyncSerializer.note(note),
        updatedAt: SyncSerializer.instant(note.createdAt),
      );
    }

    for (final RentalDocument document in _storage.documents.values) {
      await _tracker.trackEntity(
        'document',
        document.id,
        SyncSerializer.document(document),
        updatedAt: SyncSerializer.instant(
          document.closedAt ?? document.createdAt,
        ),
      );
    }
  }
}
