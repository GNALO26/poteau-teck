import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

import '../../core/config/sync_config.dart';
import 'sync_models.dart';

/// Secrets de synchronisation : identifiant d'appareil, token, empreintes
/// hors ligne des comptes nominatifs et changements de code en attente.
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

  String get _offlineCodesKey => 'sync_offline_codes:$_suffix';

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

  /// Remplace la liste des empreintes hors ligne (réponse serveur).
  Future<void> importOfflineCodes(
    List<OfflineCode> codes,
    SyncCodePolicy policy, {
    bool updateCustomized = true,
  }) async {
    final List<OfflineCode> active =
        codes.where((OfflineCode code) => code.isActive).toList();
    await _writeOfflineCodes(active);
    await _writeLegacyRoleCodes(active);

    if (updateCustomized) {
      await _storage.write(
        key: 'codes_customized',
        value: policy.mustChange ? 'false' : 'true',
      );
    }
    await _storage.write(key: _codesSyncedKey, value: 'true');
    await _storage.write(key: _codePolicyKey, value: jsonEncode(policy.toMap()));
  }

  /// Ajoute, met à jour ou retire un compte de la liste hors ligne (pull).
  Future<void> upsertOfflineCode(
    OfflineCode code,
    SyncCodePolicy policy, {
    bool updateCustomized = false,
  }) async {
    final List<OfflineCode> current = await storedOfflineCodes();
    final List<OfflineCode> next = current
        .where((OfflineCode item) => item.id != code.id)
        .toList();
    if (code.isActive) next.add(code);

    await _writeOfflineCodes(next);
    await _writeLegacyRoleCodes(next);

    if (updateCustomized) {
      await _storage.write(
        key: 'codes_customized',
        value: policy.mustChange ? 'false' : 'true',
      );
    }
    await _storage.write(key: _codesSyncedKey, value: 'true');
    await _storage.write(key: _codePolicyKey, value: jsonEncode(policy.toMap()));
  }

  Future<List<OfflineCode>> storedOfflineCodes() async {
    final String? raw = await _storage.read(key: _offlineCodesKey);
    if (raw == null || raw.isEmpty) return <OfflineCode>[];
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) return <OfflineCode>[];
      return decoded
          .whereType<Map>()
          .map((Map<dynamic, dynamic> item) => OfflineCode.fromMap(item))
          .toList();
    } catch (_) {
      return <OfflineCode>[];
    }
  }

  /// Vérifie un code contre l'ensemble des empreintes hors ligne des comptes
  /// actifs et renvoie le compte correspondant.
  Future<OfflineCode?> identifyOffline(String code) async {
    final List<OfflineCode> codes = await storedOfflineCodes();
    for (final OfflineCode item in codes) {
      if (!item.isActive || item.salt.isEmpty) continue;
      final String digest =
          sha256.convert(utf8.encode('${item.salt}:$code')).toString();
      if (digest == item.hash) return item;
    }
    return null;
  }

  Future<void> _writeOfflineCodes(List<OfflineCode> codes) async {
    await _storage.write(
      key: _offlineCodesKey,
      value: jsonEncode(
        codes.map((OfflineCode code) => code.toMap()).toList(),
      ),
    );
  }

  /// Maintient les clés historiques (propriétaire / employé) utilisées par
  /// l'ancien écran de codes et le mode local.
  Future<void> _writeLegacyRoleCodes(List<OfflineCode> codes) async {
    for (final String role in <String>['owner', 'employee']) {
      final String prefix =
          role == 'owner' ? 'owner_code' : 'employee_code';
      final Iterable<OfflineCode> matching =
          codes.where((OfflineCode code) => code.role == role);
      if (matching.isEmpty) {
        await _storage.delete(key: '${prefix}_salt');
        await _storage.delete(key: '${prefix}_hash');
        continue;
      }
      final OfflineCode code = matching.first;
      await _storage.write(key: '${prefix}_salt', value: code.salt);
      await _storage.write(key: '${prefix}_hash', value: code.hash);
    }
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
