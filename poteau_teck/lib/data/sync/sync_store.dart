import 'dart:async';

import 'package:hive/hive.dart';
import 'package:uuid/uuid.dart';

import '../services/storage_service.dart';
import 'sync_models.dart';

/// Métadonnées, file d'envoi, conflits et file PDF locales.
class SyncStore {
  SyncStore(this._storage);

  final StorageService _storage;
  final Uuid _uuid = const Uuid();

  Box<dynamic> get _metaBox => _storage.syncMeta;
  Box<dynamic> get _outboxBox => _storage.syncOutbox;
  Box<dynamic> get _conflictBox => _storage.syncConflicts;
  Box<dynamic> get _pdfBox => _storage.syncPdf;
  Box<dynamic> get _appBox => _storage.app;

  static const String _cursorKey = 'sync_cursor';
  static const String _initializedKey = 'sync_initialized';
  static const String _bootstrapKey = 'sync_bootstrap';
  static const String _sequenceKey = 'sync_outbox_seq';
  static const String _lastSyncKey = 'sync_last_at';
  static const String _lastErrorKey = 'sync_last_error';

  String _metaKey(String entity, String id) => '$entity:$id';

  SyncEntityMeta? meta(String entity, String id) {
    final Object? raw = _metaBox.get(_metaKey(entity, id));
    if (raw is! Map) return null;
    try {
      return SyncEntityMeta.fromMap(Map<dynamic, dynamic>.from(raw));
    } catch (_) {
      return null;
    }
  }

  Future<void> putMeta(SyncEntityMeta meta) {
    return _metaBox.put(_metaKey(meta.entity, meta.id), meta.toMap());
  }

  Future<void> deleteMeta(String entity, String id) {
    return _metaBox.delete(_metaKey(entity, id));
  }

  int get cursor => (_appBox.get(_cursorKey, defaultValue: 0) as num).toInt();

  Future<void> setCursor(int value) => _appBox.put(_cursorKey, value);

  bool get initialized =>
      _appBox.get(_initializedKey, defaultValue: false) == true;

  Future<void> markInitialized() => _appBox.put(_initializedKey, true);

  bool get bootstrapMode =>
      _appBox.get(_bootstrapKey, defaultValue: false) == true;

  Future<void> setBootstrapMode(bool value) =>
      _appBox.put(_bootstrapKey, value);

  String? get lastSyncAt => _appBox.get(_lastSyncKey) as String?;

  Future<void> setLastSyncAt(String value) => _appBox.put(_lastSyncKey, value);

  String? get lastError => _appBox.get(_lastErrorKey) as String?;

  Future<void> setLastError(String? value) async {
    if (value == null || value.isEmpty) {
      await _appBox.delete(_lastErrorKey);
    } else {
      await _appBox.put(_lastErrorKey, value);
    }
  }

  Future<SyncOperationRecord> enqueue({
    required String entity,
    required String entityId,
    required String action,
    required Map<String, dynamic> payload,
    required String clientUpdatedAt,
    required String role,
  }) async {
    final int sequence =
        (_appBox.get(_sequenceKey, defaultValue: 0) as num).toInt() + 1;
    await _appBox.put(_sequenceKey, sequence);

    final SyncOperationRecord operation = SyncOperationRecord(
      id: _uuid.v4(),
      entity: entity,
      entityId: entityId,
      action: action,
      payload: payload,
      clientUpdatedAt: clientUpdatedAt,
      createdAt: DateTime.now().toUtc().toIso8601String(),
      sequence: sequence,
      role: role,
    );

    await _outboxBox.put(operation.id, operation.toMap());
    return operation;
  }

  List<SyncOperationRecord> pending({required bool canPushAll}) {
    final List<SyncOperationRecord> operations = <SyncOperationRecord>[];

    for (final dynamic raw in _outboxBox.values) {
      if (raw is! Map) continue;
      try {
        final SyncOperationRecord operation =
            SyncOperationRecord.fromMap(Map<dynamic, dynamic>.from(raw));
        if (operation.isDead) continue;
        if (!canPushAll && operation.role != 'employee') continue;
        operations.add(operation);
      } catch (_) {
        continue;
      }
    }

    operations.sort(
      (SyncOperationRecord a, SyncOperationRecord b) =>
          a.sequence.compareTo(b.sequence),
    );

    return operations;
  }

  Future<void> updateOperation(SyncOperationRecord operation) {
    return _outboxBox.put(operation.id, operation.toMap());
  }

  Future<void> removeOperation(String id) => _outboxBox.delete(id);

  int pendingCount({required bool canPushAll}) => pending(canPushAll: canPushAll).length;

  int get deadCount {
    int count = 0;
    for (final dynamic raw in _outboxBox.values) {
      if (raw is Map && raw['status'] == 'dead') count++;
    }
    return count;
  }

  List<SyncOperationRecord> deadOperations() {
    final List<SyncOperationRecord> operations = <SyncOperationRecord>[];
    for (final dynamic raw in _outboxBox.values) {
      if (raw is! Map) continue;
      try {
        final SyncOperationRecord operation =
            SyncOperationRecord.fromMap(Map<dynamic, dynamic>.from(raw));
        if (operation.isDead) operations.add(operation);
      } catch (_) {
        continue;
      }
    }
    return operations;
  }

  Future<void> retryDeadOperations() async {
    for (final SyncOperationRecord operation in deadOperations()) {
      await updateOperation(operation.copyWith(
        status: 'pending',
        attempts: 0,
        lastError: '',
      ));
    }
  }

  Future<void> discardDeadOperations() async {
    for (final SyncOperationRecord operation in deadOperations()) {
      await removeOperation(operation.id);
    }
  }

  List<SyncConflictRecord> conflicts() {
    final List<SyncConflictRecord> list = <SyncConflictRecord>[];
    for (final dynamic raw in _conflictBox.values) {
      if (raw is! Map) continue;
      try {
        list.add(
          SyncConflictRecord.fromMap(Map<dynamic, dynamic>.from(raw)),
        );
      } catch (_) {
        continue;
      }
    }
    list.sort(
      (SyncConflictRecord a, SyncConflictRecord b) =>
          b.detectedAt.compareTo(a.detectedAt),
    );
    return list;
  }

  Future<SyncConflictRecord> addConflict({
    required String type,
    required String message,
    String? entity,
    String? entityId,
    Map<String, dynamic> details = const <String, dynamic>{},
  }) async {
    final SyncConflictRecord record = SyncConflictRecord(
      id: _uuid.v4(),
      type: type,
      message: message,
      detectedAt: DateTime.now().toUtc().toIso8601String(),
      entity: entity,
      entityId: entityId,
      details: details,
    );
    await _conflictBox.put(record.id, record.toMap());
    return record;
  }

  Future<void> resolveConflict(String id) async {
    final Object? raw = _conflictBox.get(id);
    if (raw is! Map) return;
    final Map<String, dynamic> map = Map<String, dynamic>.from(raw);
    map['resolved'] = true;
    await _conflictBox.put(id, map);
  }

  int get unresolvedConflictCount => conflicts()
      .where((SyncConflictRecord conflict) => !conflict.resolved)
      .length;

  Future<void> enqueuePdf(String documentId) {
    return _pdfBox.put(documentId, <String, dynamic>{
      'document_id': documentId,
      'added_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  List<String> pdfQueue() {
    return _pdfBox.values
        .whereType<Map>()
        .map((Map<dynamic, dynamic> map) => map['document_id'] as String?)
        .whereType<String>()
        .toList();
  }

  Future<void> removePdf(String documentId) => _pdfBox.delete(documentId);
}
