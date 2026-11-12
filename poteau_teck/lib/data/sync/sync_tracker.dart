import '../../core/config/sync_config.dart';
import 'sync_events.dart';
import 'sync_models.dart';
import 'sync_serializer.dart';
import 'sync_store.dart';

/// Enregistre les écritures locales dans la file de synchronisation.
class SyncTracker {
  SyncTracker({
    required SyncStore store,
    required String Function() role,
  })  : _store = store,
        _role = role;

  final SyncStore _store;
  final String Function() _role;

  Future<void> trackEntity(
    String entity,
    String id,
    Map<String, dynamic> payload, {
    String? updatedAt,
  }) async {
    if (!SyncConfig.enabled) return;

    final String hash = SyncSerializer.hashPayload(payload);
    final SyncEntityMeta? existing = _store.meta(entity, id);

    if (existing != null && existing.hash == hash && !existing.deleted) {
      return;
    }

    final String stamp = _monotonic(updatedAt, existing?.updatedAt);

    await _store.putMeta(
      SyncEntityMeta(
        entity: entity,
        id: id,
        updatedAt: stamp,
        hash: hash,
        serverRevision: existing?.serverRevision,
      ),
    );

    await _store.enqueue(
      entity: entity,
      entityId: id,
      action: 'upsert',
      payload: payload,
      clientUpdatedAt: stamp,
      role: _role(),
    );

    SyncEvents.notifyMutation();
  }

  Future<void> trackDelete(
    String entity,
    String id, {
    String? updatedAt,
  }) async {
    if (!SyncConfig.enabled) return;

    final SyncEntityMeta? existing = _store.meta(entity, id);
    final String stamp = _monotonic(updatedAt, existing?.updatedAt);

    await _store.putMeta(
      SyncEntityMeta(
        entity: entity,
        id: id,
        updatedAt: stamp,
        hash: existing?.hash,
        serverRevision: existing?.serverRevision,
        deleted: true,
      ),
    );

    await _store.enqueue(
      entity: entity,
      entityId: id,
      action: 'delete',
      payload: <String, dynamic>{'id': id},
      clientUpdatedAt: stamp,
      role: _role(),
    );

    SyncEvents.notifyMutation();
  }

  Future<void> trackAppend(
    String entity,
    String id,
    Map<String, dynamic> payload, {
    required String updatedAt,
  }) async {
    if (!SyncConfig.enabled) return;

    await _store.enqueue(
      entity: entity,
      entityId: id,
      action: 'upsert',
      payload: payload,
      clientUpdatedAt: updatedAt,
      role: _role(),
    );

    SyncEvents.notifyMutation();
  }

  String _monotonic(String? requested, String? previous) {
    final DateTime now = DateTime.now().toUtc();
    DateTime value = requested == null || requested.isEmpty
        ? now
        : (DateTime.tryParse(requested)?.toUtc() ?? now);

    final DateTime? last = previous == null || previous.isEmpty
        ? null
        : DateTime.tryParse(previous)?.toUtc();

    if (last != null && !value.isAfter(last)) {
      value = last.add(const Duration(milliseconds: 1));
    }

    return value.toIso8601String();
  }
}
