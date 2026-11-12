import '../models/company_settings.dart';
import '../services/storage_service.dart';
import 'secure_sync_store.dart';
import 'sync_models.dart';
import 'sync_serializer.dart';
import 'sync_store.dart';

/// Applique les changements venus du serveur sans passer par l'outbox.
class SyncRemoteApplier {
  SyncRemoteApplier({
    required SyncStore store,
    required StorageService storage,
    required SecureSyncStore secure,
  })  : _store = store,
        _storage = storage,
        _secure = secure;

  final SyncStore _store;
  final StorageService _storage;
  final SecureSyncStore _secure;

  Future<int> applyChanges(List<dynamic> changes) async {
    int applied = 0;

    for (final dynamic raw in changes) {
      if (raw is! Map) continue;
      final Map<String, dynamic> change = Map<String, dynamic>.from(raw);
      if (await _applyOne(change)) applied++;
    }

    return applied;
  }

  Future<bool> _applyOne(Map<String, dynamic> change) async {
    final String entity = change['entity'] as String? ?? '';
    final String id = change['id']?.toString() ?? '';
    final bool deleted = change['deleted'] == true;
    final Map<String, dynamic>? data = change['data'] is Map
        ? Map<String, dynamic>.from(change['data'] as Map)
        : null;

    if (id.isEmpty) return false;

    switch (entity) {
      case 'settings':
        return _applySettings(data);
      case 'material':
        return _applyLwwEntity(
          entity: entity,
          id: id,
          data: data,
          deleted: deleted,
          put: (Map<String, dynamic> payload) =>
              _storage.materials.put(id, SyncSerializer.materialFrom(payload)),
          remove: () => _storage.materials.delete(id),
        );
      case 'client':
        return _applyLwwEntity(
          entity: entity,
          id: id,
          data: data,
          deleted: deleted,
          put: (Map<String, dynamic> payload) =>
              _storage.clients.put(id, SyncSerializer.clientFrom(payload)),
          remove: () => _storage.clients.delete(id),
        );
      case 'note':
        return _applyLwwEntity(
          entity: entity,
          id: id,
          data: data,
          deleted: deleted,
          put: (Map<String, dynamic> payload) =>
              _storage.notes.put(id, SyncSerializer.noteFrom(payload)),
          remove: () => _storage.notes.delete(id),
        );
      case 'document':
        return _applyDocument(id, data, deleted);
      case 'audit_entry':
        if (data == null) return false;
        await _storage.audit.put(id, SyncSerializer.auditFrom(data));
        return true;
      case 'stock_movement':
        if (data == null) return false;
        await _storage.movements.put(id, SyncSerializer.stockMovementFrom(data));
        return true;
      case 'user_codes':
        return _applyUserCodes(data);
      default:
        return false;
    }
  }

  Future<bool> _applySettings(Map<String, dynamic>? data) async {
    if (data == null) return false;

    final CompanySettings current =
        _storage.settings.get('company') ?? CompanySettings();
    final String? serverUpdatedAt = data['client_updated_at'] as String?;
    final SyncEntityMeta? meta = _store.meta('settings', '1');

    // Sur un appareil neuf, les paramètres locaux sont les valeurs par défaut :
    // le premier pull doit appliquer les paramètres du serveur. Une
    // modification locale déjà suivie (meta) plus récente gagne.
    if (meta != null &&
        _isAfter(meta.updatedAt, serverUpdatedAt)) {
      return false;
    }

    final settings = SyncSerializer.settingsFrom(data, current);
    await _storage.settings.put('company', settings);
    await _store.putMeta(
      SyncEntityMeta(
        entity: 'settings',
        id: '1',
        updatedAt: serverUpdatedAt ?? DateTime.now().toUtc().toIso8601String(),
        hash: SyncSerializer.hashPayload(data),
        serverRevision: (data['server_revision'] as num?)?.toInt(),
      ),
    );
    return true;
  }

  Future<bool> _applyLwwEntity({
    required String entity,
    required String id,
    required Map<String, dynamic>? data,
    required bool deleted,
    required Future<void> Function(Map<String, dynamic> payload) put,
    required Future<void> Function() remove,
  }) async {
    final SyncEntityMeta? meta = _store.meta(entity, id);

    if (deleted || data == null) {
      await remove();
      await _store.putMeta(
        SyncEntityMeta(
          entity: entity,
          id: id,
          updatedAt: DateTime.now().toUtc().toIso8601String(),
          hash: meta?.hash,
          serverRevision: meta?.serverRevision,
          deleted: true,
        ),
      );
      return true;
    }

    if (meta != null && _isAfter(meta.updatedAt, data['client_updated_at'])) {
      return false;
    }

    await put(data);
    await _store.putMeta(
      SyncEntityMeta(
        entity: entity,
        id: id,
        updatedAt: data['client_updated_at'] as String? ??
            DateTime.now().toUtc().toIso8601String(),
        hash: SyncSerializer.hashPayload(data),
        serverRevision: (data['server_revision'] as num?)?.toInt(),
      ),
    );
    return true;
  }

  Future<bool> _applyDocument(
    String id,
    Map<String, dynamic>? data,
    bool deleted,
  ) async {
    if (data == null) {
      if (deleted) {
        await _storage.documents.delete(id);
        return true;
      }
      return false;
    }

    final SyncEntityMeta? meta = _store.meta('document', id);

    if (meta != null && _isAfter(meta.updatedAt, data['client_updated_at'])) {
      return false;
    }

    final document = SyncSerializer.documentFrom(data);
    await _storage.documents.put(id, document);
    await _store.putMeta(
      SyncEntityMeta(
        entity: 'document',
        id: id,
        updatedAt: data['client_updated_at'] as String? ??
            DateTime.now().toUtc().toIso8601String(),
        hash: SyncSerializer.hashPayload(data),
        serverRevision: (data['server_revision'] as num?)?.toInt(),
        deleted: document.isDeleted,
      ),
    );
    return true;
  }

  Future<bool> _applyUserCodes(Map<String, dynamic>? data) async {
    if (data == null) return false;

    final String role = data['role'] as String? ?? '';
    if (role != 'owner' && role != 'employee') return false;

    final Map<String, dynamic>? pending =
        await _secure.pendingCodeChange(role);
    final String? serverUpdatedAt = data['updated_at'] as String?;

    if (pending != null &&
        _isAfter(pending['updated_at'] as String?, serverUpdatedAt)) {
      return false;
    }

    final SyncCodePolicy policy = await _secure.codePolicy();
    final OfflineCode code = OfflineCode.fromMap(data);

    await _secure.importOfflineCodes(
      <OfflineCode>[code],
      policy,
      updateCustomized: false,
    );

    if (pending != null) {
      await _secure.clearPendingCodeChange(role);
    }

    return true;
  }

  bool _isAfter(String? left, Object? right) {
    if (left == null || right is! String) return false;
    final DateTime? a = DateTime.tryParse(left);
    final DateTime? b = DateTime.tryParse(right);
    if (a == null || b == null) return false;
    return a.isAfter(b);
  }
}
