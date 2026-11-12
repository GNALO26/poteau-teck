import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

import '../../core/config/sync_config.dart';
import 'sync_models.dart';

/// Secrets de synchronisation : identifiant d'appareil, token, empreintes
/// hors ligne et changements de code en attente.
class SecureSyncStore {
  SecureSyncStore({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  final FlutterSecureStorage _storage;
  final Uuid _uuid = const Uuid();

  static const String _deviceIdKey = 'sync_device_id';
  static const String _codesSyncedKey = 'sync_codes_synced';
  static const String _codePolicyKey = 'sync_code_policy';
  static const String _pendingCodesKey = 'sync_pending_codes';

  String get _suffix => SyncConfig.baseUrl;

  Future<String> deviceId() async {
    final String? existing = await _storage.read(key: _deviceIdKey);
    if (existing != null && existing.isNotEmpty) return existing;

    final String created = _uuid.v4();
    await _storage.write(key: _deviceIdKey, value: created);
    return created;
  }

  Future<String?> token() async {
    if (_suffix.isEmpty) return null;
    return _storage.read(key: 'sync_token:$_suffix');
  }

  Future<String?> role() async {
    if (_suffix.isEmpty) return null;
    return _storage.read(key: 'sync_role:$_suffix');
  }

  Future<void> saveSession({
    required String token,
    required String role,
  }) async {
    if (_suffix.isEmpty) return;
    await _storage.write(key: 'sync_token:$_suffix', value: token);
    await _storage.write(key: 'sync_role:$_suffix', value: role);
    await _storage.write(key: _codesSyncedKey, value: 'true');
  }

  Future<void> clearSession() async {
    if (_suffix.isEmpty) return;
    await _storage.delete(key: 'sync_token:$_suffix');
    await _storage.delete(key: 'sync_role:$_suffix');
  }

  Future<bool> get codesSynced async {
    return (await _storage.read(key: _codesSyncedKey)) == 'true';
  }

  Future<void> importOfflineCodes(
    List<OfflineCode> codes,
    SyncCodePolicy policy, {
    bool updateCustomized = true,
  }) async {
    for (final OfflineCode code in codes) {
      final String prefix =
          code.role == 'owner' ? 'owner_code' : 'employee_code';
      await _storage.write(key: '${prefix}_salt', value: code.salt);
      await _storage.write(key: '${prefix}_hash', value: code.hash);
    }

    if (updateCustomized) {
      await _storage.write(
        key: 'codes_customized',
        value: policy.mustChange ? 'false' : 'true',
      );
    }
    await _storage.write(key: _codesSyncedKey, value: 'true');
    await _storage.write(key: _codePolicyKey, value: jsonEncode(policy.toMap()));
  }

  Future<SyncCodePolicy> codePolicy() async {
    final String? raw = await _storage.read(key: _codePolicyKey);
    if (raw == null || raw.isEmpty) return const SyncCodePolicy();
    try {
      return SyncCodePolicy.fromMap(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
    } catch (_) {
      return const SyncCodePolicy();
    }
  }

  Future<void> saveCodePolicy(SyncCodePolicy policy) async {
    await _storage.write(key: _codePolicyKey, value: jsonEncode(policy.toMap()));
  }

  Future<void> savePendingCodeChange({
    required String role,
    required String currentCode,
    required String newCode,
  }) async {
    final Map<String, dynamic> pending = await _pendingCodeChanges();
    pending[role] = <String, dynamic>{
      'current_code': currentCode,
      'new_code': newCode,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
    await _storage.write(key: _pendingCodesKey, value: jsonEncode(pending));
  }

  Future<Map<String, dynamic>?> pendingCodeChange(String role) async {
    final Map<String, dynamic> pending = await _pendingCodeChanges();
    final Object? value = pending[role];
    return value is Map ? Map<String, dynamic>.from(value) : null;
  }

  Future<void> clearPendingCodeChange(String role) async {
    final Map<String, dynamic> pending = await _pendingCodeChanges();
    pending.remove(role);
    await _storage.write(key: _pendingCodesKey, value: jsonEncode(pending));
  }

  Future<Map<String, dynamic>> _pendingCodeChanges() async {
    final String? raw = await _storage.read(key: _pendingCodesKey);
    if (raw == null || raw.isEmpty) return <String, dynamic>{};
    try {
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return <String, dynamic>{};
    }
  }
}
