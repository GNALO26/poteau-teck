import '../../core/config/sync_config.dart';
import '../../core/constants.dart';
import 'number_range_store.dart';
import 'secure_sync_store.dart';
import 'sync_api.dart';
import 'sync_models.dart';
import 'sync_serializer.dart';
import 'sync_store.dart';

class SyncLoginOutcome {
  const SyncLoginOutcome({
    required this.success,
    this.role,
    this.userId,
    this.name,
    this.offline = false,
    this.error,
    this.bootstrap = false,
  });

  final bool success;
  final String? role;
  final String? userId;
  final String? name;
  final bool offline;
  final String? error;
  final bool bootstrap;

  static const SyncLoginOutcome offlineFallback =
      SyncLoginOutcome(success: false, offline: true);
}

class SyncCodeChangeResult {
  const SyncCodeChangeResult({required this.success, this.error});

  final bool success;
  final String? error;
}

class SyncUsersResult {
  const SyncUsersResult({
    required this.success,
    this.users = const <Map<String, dynamic>>[],
    this.error,
  });

  final bool success;
  final List<Map<String, dynamic>> users;
  final String? error;
}

/// Authentification serveur, import des empreintes hors ligne et partage des
/// plages de numéros.
class SyncAuthService {
  SyncAuthService({
    required SyncApi api,
    required SecureSyncStore secure,
    required SyncStore store,
    required NumberRangeStore ranges,
  })  : _api = api,
        _secure = secure,
        _store = store,
        _ranges = ranges;

  final SyncApi _api;
  final SecureSyncStore _secure;
  final SyncStore _store;
  final NumberRangeStore _ranges;

  Future<SyncLoginOutcome> login(String code) async {
    if (!SyncConfig.enabled) {
      return const SyncLoginOutcome(
        success: false,
        error: 'Synchronisation non configurée.',
      );
    }

    final String deviceId = await _secure.deviceId();

    try {
      final Map<String, dynamic> response = await _api.login(
        code: code,
        deviceId: deviceId,
        deviceName: 'Poteau Teck · ${SyncConfig.platform}',
        platform: SyncConfig.platform,
        appVersion: AppConstants.appVersion,
      );

      final String? token = response['token'] as String?;
      final Map<String, dynamic>? user = response['user'] is Map
          ? Map<String, dynamic>.from(response['user'] as Map)
          : null;
      final String? role = user?['role'] as String?;
      final String? userId = user?['id'] as String?;
      final String? name = user?['name'] as String?;

      if (token == null || role == null) {
        return const SyncLoginOutcome(
          success: false,
          error: 'Réponse du serveur incomplète.',
        );
      }

      await _secure.saveSession(token: token, role: role);

      final SyncCodePolicy policy = SyncCodePolicy.fromMap(
        response['code_policy'] is Map
            ? Map<String, dynamic>.from(response['code_policy'] as Map)
            : null,
      );

      await _secure.importOfflineCodes(
        SyncSerializer.offlineCodesFrom(
          (response['offline_codes'] as List<dynamic>?) ?? const <dynamic>[],
        ),
        policy,
      );

      await _secure.saveCodePolicy(policy);

      final List<dynamic> ranges =
          (response['number_ranges'] as List<dynamic>?) ?? const <dynamic>[];
      await _ranges.seedFromServer(ranges);

      final bool bootstrap = response['bootstrap_required'] == true;
      await _store.setBootstrapMode(bootstrap);

      return SyncLoginOutcome(
        success: true,
        role: role,
        userId: userId,
        name: name,
        bootstrap: bootstrap,
      );
    } on SyncApiException catch (error) {
      if (error.isAuthError || error.isValidationError) {
        return SyncLoginOutcome(
          success: false,
          error: error.message,
        );
      }

      return const SyncLoginOutcome(
        success: false,
        offline: true,
      );
    }
  }

  Future<bool> get hasSession async => (await _secure.token()) != null;

  Future<String?> get role => _secure.role();

  Future<SyncCodePolicy> get policy => _secure.codePolicy();

  Future<bool> get codesSynced => _secure.codesSynced;

  Future<OfflineCode?> identifyOffline(String code) =>
      _secure.identifyOffline(code);

  Future<SyncCodeChangeResult> changeCode({
    required String role,
    required String currentCode,
    required String newCode,
  }) async {
    final String? token = await _secure.token();
    final String? storedRole = await _secure.role();

    if (token == null || storedRole == null) {
      return const SyncCodeChangeResult(
        success: false,
        error: 'Connexion au serveur requise pour modifier les codes.',
      );
    }

    final String deviceId = await _secure.deviceId();

    try {
      final Map<String, dynamic> response = await _api.changeCode(
        token: token,
        deviceId: deviceId,
        currentCode: currentCode,
        targetRole: role,
        newCode: newCode,
      );

      await _applyCredentials(response);

      return const SyncCodeChangeResult(success: true);
    } on SyncApiException catch (error) {
      return SyncCodeChangeResult(success: false, error: error.message);
    }
  }

  Future<SyncCodeChangeResult> resetCode({
    required String role,
    required String currentCode,
  }) async {
    final String? token = await _secure.token();
    final String? storedRole = await _secure.role();

    if (token == null || storedRole == null) {
      return const SyncCodeChangeResult(
        success: false,
        error: 'Connexion au serveur requise pour réinitialiser les codes.',
      );
    }

    final String deviceId = await _secure.deviceId();

    try {
      final Map<String, dynamic> response = await _api.resetCode(
        token: token,
        deviceId: deviceId,
        currentCode: currentCode,
        targetRole: role,
      );

      await _applyCredentials(response);

      return const SyncCodeChangeResult(success: true);
    } on SyncApiException catch (error) {
      return SyncCodeChangeResult(success: false, error: error.message);
    }
  }

  Future<SyncUsersResult> fetchUsers() async {
    final _Session? session = await _session();
    if (session == null) {
      return const SyncUsersResult(
        success: false,
        error: 'Connexion au serveur requise pour gérer les comptes.',
      );
    }

    try {
      final Map<String, dynamic> response = await _api.listUsers(
        token: session.token,
        deviceId: session.deviceId,
      );

      final List<Map<String, dynamic>> users =
          ((response['users'] as List<dynamic>?) ?? const <dynamic>[])
              .whereType<Map>()
              .map((Map<dynamic, dynamic> item) =>
                  Map<String, dynamic>.from(item))
              .toList();

      return SyncUsersResult(success: true, users: users);
    } on SyncApiException catch (error) {
      return SyncUsersResult(success: false, error: error.message);
    }
  }

  Future<SyncCodeChangeResult> createEmployee({
    required String name,
    required String code,
  }) async {
    final _Session? session = await _session();
    if (session == null) {
      return const SyncCodeChangeResult(
        success: false,
        error: 'Connexion au serveur requise pour créer un employé.',
      );
    }

    try {
      final Map<String, dynamic> response = await _api.createUser(
        token: session.token,
        deviceId: session.deviceId,
        name: name,
        code: code,
      );

      await _applyCredentials(response);

      return const SyncCodeChangeResult(success: true);
    } on SyncApiException catch (error) {
      return SyncCodeChangeResult(success: false, error: error.message);
    }
  }

  Future<SyncCodeChangeResult> updateEmployee({
    required String userId,
    String? name,
    bool? isActive,
  }) async {
    final _Session? session = await _session();
    if (session == null) {
      return const SyncCodeChangeResult(
        success: false,
        error: 'Connexion au serveur requise pour modifier un employé.',
      );
    }

    try {
      final Map<String, dynamic> response = await _api.updateUser(
        token: session.token,
        deviceId: session.deviceId,
        userId: userId,
        name: name,
        isActive: isActive,
      );

      await _applyCredentials(response);

      return const SyncCodeChangeResult(success: true);
    } on SyncApiException catch (error) {
      return SyncCodeChangeResult(success: false, error: error.message);
    }
  }

  Future<SyncCodeChangeResult> updateEmployeeCode({
    required String userId,
    required String currentCode,
    required String newCode,
  }) async {
    final _Session? session = await _session();
    if (session == null) {
      return const SyncCodeChangeResult(
        success: false,
        error: 'Connexion au serveur requise pour modifier un code.',
      );
    }

    try {
      final Map<String, dynamic> response = await _api.updateUserCode(
        token: session.token,
        deviceId: session.deviceId,
        userId: userId,
        currentCode: currentCode,
        newCode: newCode,
      );

      await _applyCredentials(response);

      return const SyncCodeChangeResult(success: true);
    } on SyncApiException catch (error) {
      return SyncCodeChangeResult(success: false, error: error.message);
    }
  }

  Future<void> logout() async {
    final String? token = await _secure.token();

    if (token != null) {
      try {
        await _api.logout(
          token: token,
          deviceId: await _secure.deviceId(),
        );
      } catch (_) {
        // La déconnexion locale reste possible hors ligne.
      }
    }

    await _secure.clearSession();
  }

  Future<void> _applyCredentials(Map<String, dynamic> response) async {
    final SyncCodePolicy policy = SyncCodePolicy.fromMap(
      response['code_policy'] is Map
          ? Map<String, dynamic>.from(response['code_policy'] as Map)
          : null,
    );

    await _secure.importOfflineCodes(
      SyncSerializer.offlineCodesFrom(
        (response['offline_codes'] as List<dynamic>?) ?? const <dynamic>[],
      ),
      policy,
    );

    await _secure.saveCodePolicy(policy);
  }

  Future<_Session?> _session() async {
    final String? token = await _secure.token();
    final String? storedRole = await _secure.role();
    if (token == null || storedRole == null) return null;
    return _Session(token: token, deviceId: await _secure.deviceId());
  }
}

class _Session {
  const _Session({required this.token, required this.deviceId});

  final String token;
  final String deviceId;
}
