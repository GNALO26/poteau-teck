import 'dart:async';

import 'package:uuid/uuid.dart';

import '../../core/config/sync_config.dart';
import '../models/enums.dart';
import '../models/rental_document.dart';
import '../repositories/settings_repository.dart';
import '../services/pdf_service.dart';
import '../services/storage_service.dart';
import 'number_range_store.dart';
import 'secure_sync_store.dart';
import 'sync_api.dart';
import 'sync_models.dart';
import 'sync_reconciler.dart';
import 'sync_remote_applier.dart';
import 'sync_store.dart';

class SyncEngine {
  SyncEngine({
    required SyncApi api,
    required SecureSyncStore secure,
    required SyncStore store,
    required SyncReconciler reconciler,
    required SyncRemoteApplier applier,
    required NumberRangeStore ranges,
    required StorageService storage,
    required SettingsRepository settings,
    PdfService? pdfService,
  })  : _api = api,
        _secure = secure,
        _store = store,
        _reconciler = reconciler,
        _applier = applier,
        _ranges = ranges,
        _storage = storage,
        _settings = settings,
        _pdf = pdfService ?? PdfService();

  final SyncApi _api;
  final SecureSyncStore _secure;
  final SyncStore _store;
  final SyncReconciler _reconciler;
  final SyncRemoteApplier _applier;
  final NumberRangeStore _ranges;
  final StorageService _storage;
  final SettingsRepository _settings;
  final PdfService _pdf;

  Future<SyncReport>? _running;

  static const Set<String> _permanentErrors = <String>{
    'VALIDATION',
    'OWNER_ONLY',
    'NUMBER_DUPLICATE',
    'NUMBER_NOT_IN_RANGE',
    'NUMBER_IMMUTABLE',
    'NUMBER_PREFIX_INVALID',
    'DOCUMENT_CLOSED',
    'DOCUMENT_DELETED',
    'DOCUMENT_NOT_FOUND',
    'TYPE_CHANGED',
    'ORIGIN_DUPLICATE',
    'MATERIAL_QUANTITY_TOO_LOW',
    'MATERIAL_NOT_FOUND',
    'MATERIAL_DELETED',
    'CLIENT_NOT_FOUND',
    'NOTE_NOT_FOUND',
    'QUOTE_HAS_CHILDREN',
    'ID_MISMATCH',
    'DELETE_CLOSED_ONLY',
    'RETURN_LINE_MISSING',
    'OVER_RETURN',
    'RETURN_NOT_ALLOWED',
    'PAYMENT_DATE_INVALID',
    'RETURN_DATE_INVALID',
    'DATES_INVALID',
    'DATES_REQUIRED',
    'DISCOUNT_TOO_HIGH',
    'AMOUNT_INVALID',
    'DAYS_REQUIRED',
    'LINE_OWNERSHIP',
    'OP_ID_REUSED',
  };

  Future<SyncReport> syncNow() {
    if (!SyncConfig.enabled) {
      return Future<SyncReport>.value(SyncReport.disabledReport);
    }

    final Future<SyncReport>? running = _running;
    if (running != null) return running;

    final Future<SyncReport> future = _run();
    _running = future;

    return future.whenComplete(() {
      _running = null;
    });
  }

  Future<SyncReport> _run() async {
    var pushed = 0;
    var pulled = 0;
    var conflicts = 0;

    try {
      await _reconciler.ensureInitialized();

      final String? token = await _secure.token();

      if (token == null) {
        return SyncReport.needsLoginReport;
      }

      final String deviceId = await _secure.deviceId();
      final String role = await _secure.role() ?? 'owner';
      final bool canPushAll = role == 'owner';
      int loopGuard = 0;

      // Un appareil secondaire récupère d'abord l'état du serveur ; seul
      // l'appareil primaire d'un serveur vide pousse avant de tirer.
      if (!_store.bootstrapMode) {
        pulled += await _pullChanges(token, deviceId);
      }

      while (loopGuard < 20) {
        loopGuard++;

        final List<SyncOperationRecord> pending =
            _store.pending(canPushAll: canPushAll);

        if (pending.isEmpty) break;

        final List<SyncOperationRecord> batch =
            pending.take(50).toList(growable: false);

        final Map<String, dynamic> response = await _api.push(
          token: token,
          deviceId: deviceId,
          bootstrap: _store.bootstrapMode,
          operations: batch
              .map((SyncOperationRecord op) => _wireOperation(op))
              .toList(growable: false),
        );

        final List<dynamic> results =
            (response['results'] as List<dynamic>?) ?? const <dynamic>[];

        if (results.isEmpty) break;

        final Map<String, SyncOperationRecord> byId =
            <String, SyncOperationRecord>{
          for (final SyncOperationRecord op in batch) op.id: op,
        };

        bool rejected = false;
        int handled = 0;

        for (final dynamic raw in results) {
          if (raw is! Map) continue;
          final Map<String, dynamic> result = Map<String, dynamic>.from(raw);
          final String opId = result['op_id'] as String? ?? '';
          final SyncOperationRecord? op = byId[opId];
          if (op == null) continue;

          final String status = result['status'] as String? ?? '';

          if (status == 'applied' || status == 'duplicate') {
            handled++;
            await _store.removeOperation(op.id);
            await _recordAppliedMeta(op, result);
            pushed++;
            continue;
          }

          if (status == 'conflict') {
            handled++;
            await _applyConflictPayload(op, result);
            await _store.removeOperation(op.id);
            await _store.addConflict(
              type: 'conflict',
              message: result['message'] as String? ??
                  'Conflit de synchronisation.',
              entity: op.entity,
              entityId: op.entityId,
              details: result,
            );
            conflicts++;
            continue;
          }

          if (status == 'rejected') {
            handled++;
            rejected = true;
            final int attempts = op.attempts + 1;
            final String errorCode =
                result['error_code'] as String? ?? 'SYNC_ERROR';
            final bool dead = attempts >= 3 ||
                _permanentErrors.contains(errorCode);

            await _store.updateOperation(op.copyWith(
              attempts: attempts,
              lastError: result['message'] as String? ?? errorCode,
              status: dead ? 'dead' : 'pending',
            ));

            await _store.addConflict(
              type: 'sync_error',
              message: result['message'] as String? ?? errorCode,
              entity: op.entity,
              entityId: op.entityId,
              details: <String, dynamic>{
                'error_code': errorCode,
                'dead': dead,
              },
            );

            conflicts++;
          }
        }

        if (rejected || handled == 0) break;
      }

      if (_store.bootstrapMode && _store.pending(canPushAll: true).isEmpty) {
        await _store.setBootstrapMode(false);
      }

      pulled += await _pullChanges(token, deviceId);

      await _allocateRangesIfNeeded(token, deviceId);
      await _processPdfQueue(token, deviceId);

      await _store.setLastSyncAt(DateTime.now().toUtc().toIso8601String());
      await _store.setLastError(null);

      return SyncReport(
        success: true,
        pushed: pushed,
        pulled: pulled,
        conflicts: conflicts,
      );
    } on SyncApiException catch (error) {
      await _store.setLastError(error.message);

      if (error.isAuthError) {
        await _secure.clearSession();
        return SyncReport(needsLogin: true, error: error.message);
      }

      return SyncReport(error: error.message);
    } catch (error) {
      await _store.setLastError(error.toString());
      return SyncReport(error: 'Synchronisation impossible : $error');
    }
  }

  Future<int> _pullChanges(String token, String deviceId) async {
    int cursor = _store.cursor;
    bool hasMore = true;
    int guard = 0;
    int applied = 0;

    while (hasMore && guard < 50) {
      final Map<String, dynamic> response = await _api.pull(
        token: token,
        deviceId: deviceId,
        cursor: cursor,
      );

      final List<dynamic> changes =
          (response['changes'] as List<dynamic>?) ?? const <dynamic>[];

      applied += await _applier.applyChanges(changes);

      cursor = (response['cursor'] as num?)?.toInt() ?? cursor;
      await _store.setCursor(cursor);
      hasMore = response['has_more'] == true;
      guard++;
    }

    return applied;
  }

  Map<String, dynamic> _wireOperation(SyncOperationRecord op) {
    return <String, dynamic>{
      'op_id': op.id,
      'action': op.action,
      'entity': op.entity,
      'entity_id': op.entityId,
      'client_updated_at': op.clientUpdatedAt,
      'payload': op.payload,
    };
  }

  Future<void> _recordAppliedMeta(
    SyncOperationRecord op,
    Map<String, dynamic> result,
  ) async {
    final SyncEntityMeta? meta = _store.meta(op.entity, op.entityId);
    final Map<String, dynamic>? payload = result['payload'] is Map
        ? Map<String, dynamic>.from(result['payload'] as Map)
        : null;

    await _store.putMeta(
      SyncEntityMeta(
        entity: op.entity,
        id: op.entityId,
        updatedAt: payload?['client_updated_at'] as String? ??
            op.clientUpdatedAt,
        hash: meta?.hash,
        serverRevision: (result['revision'] as num?)?.toInt() ??
            (payload?['server_revision'] as num?)?.toInt() ??
            meta?.serverRevision,
        deleted: op.action == 'delete',
      ),
    );
  }

  Future<void> _applyConflictPayload(
    SyncOperationRecord op,
    Map<String, dynamic> result,
  ) async {
    final Object? rawPayload = result['payload'];
    if (rawPayload is! Map) return;

    await _applier.applyChanges(<dynamic>[
      <String, dynamic>{
        'entity': op.entity,
        'id': op.entityId,
        'deleted': false,
        'data': Map<String, dynamic>.from(rawPayload),
      },
    ]);
  }

  Future<void> _allocateRangesIfNeeded(
    String token,
    String deviceId,
  ) async {
    const Uuid uuid = Uuid();

    for (final DocumentType type in <DocumentType>[
      DocumentType.invoice,
      DocumentType.quote,
    ]) {
      if (!_ranges.needsAllocation(type)) continue;

      try {
        final Map<String, dynamic> response = await _api.allocateRange(
          token: token,
          deviceId: deviceId,
          documentType: type.name,
          requestId: uuid.v4(),
        );

        final Object? range = response['number_range'];
        if (range is Map) {
          await _ranges.seedFromServer(<dynamic>[range]);
        }
      } on SyncApiException catch (error) {
        if (error.isAuthError) rethrow;
      }
    }
  }

  Future<void> _processPdfQueue(String token, String deviceId) async {
    for (final String documentId in _store.pdfQueue()) {
      try {
        final RentalDocument? document =
            _storage.documents.get(documentId);

        if (document == null) {
          await _store.removePdf(documentId);
          continue;
        }

        final bytes = await _pdf.buildDocument(document, _settings.current());

        await _api.uploadPdf(
          token: token,
          deviceId: deviceId,
          documentId: documentId,
          bytes: bytes,
        );

        await _store.removePdf(documentId);
      } catch (_) {
        // Le PDF reste générable localement ; on réessaiera plus tard.
      }
    }
  }
}
