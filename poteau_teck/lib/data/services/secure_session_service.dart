import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/app_user.dart';
import '../models/enums.dart';

/// Session ouverte conservée sur l'appareil pendant [AppConstants.sessionTimeout].
class AuthSession {
  const AuthSession({required this.user, required this.expiresAt});

  final AppUser user;
  final DateTime expiresAt;

  bool isExpired(DateTime now) => !now.toUtc().isBefore(expiresAt.toUtc());

  Map<String, dynamic> toMap() => <String, dynamic>{
        'id': user.id,
        'name': user.name,
        'role': user.role.name,
        'expires_at': expiresAt.toUtc().toIso8601String(),
      };

  static AuthSession? fromMap(Map<dynamic, dynamic> map) {
    final String roleName = map['role'] as String? ?? '';
    final String? expiresRaw = map['expires_at'] as String?;
    final DateTime? expiresAt =
        expiresRaw == null ? null : DateTime.tryParse(expiresRaw);
    if (expiresAt == null) return null;

    UserRole? role;
    for (final UserRole candidate in UserRole.values) {
      if (candidate.name == roleName) {
        role = candidate;
        break;
      }
    }
    if (role == null) return null;

    return AuthSession(
      user: AppUser(
        role: role,
        id: map['id'] as String? ?? '',
        name: map['name'] as String? ?? '',
      ),
      expiresAt: expiresAt.toUtc(),
    );
  }
}

/// Stocke la session (utilisateur + expiration) dans le stockage sécurisé.
///
/// Une session expirée ou illisible est automatiquement effacée.
class SecureSessionService {
  SecureSessionService({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  final FlutterSecureStorage _storage;

  static const String _sessionKey = 'app_auth_session';

  Future<AuthSession> saveSession({
    required AppUser user,
    required Duration duration,
    DateTime? now,
  }) async {
    final DateTime expiresAt =
        (now ?? DateTime.now()).toUtc().add(duration);
    final AuthSession session =
        AuthSession(user: user, expiresAt: expiresAt);

    await _storage.write(
      key: _sessionKey,
      value: jsonEncode(session.toMap()),
    );

    return session;
  }

  Future<AuthSession?> restore({DateTime? now}) async {
    final String? raw = await _storage.read(key: _sessionKey);
    if (raw == null || raw.isEmpty) return null;

    AuthSession? session;
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map) {
        session = AuthSession.fromMap(decoded);
      }
    } catch (_) {
      session = null;
    }

    if (session == null || session.isExpired(now ?? DateTime.now())) {
      await clear();
      return null;
    }

    return session;
  }

  Future<void> clear() => _storage.delete(key: _sessionKey);
}
