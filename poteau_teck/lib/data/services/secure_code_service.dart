import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/constants.dart';
import '../models/enums.dart';

/// Gère les codes d'accès : jamais stockés en clair, uniquement hachés
/// (SHA-256 + sel aléatoire) dans le stockage sécurisé de l'appareil.
class SecureCodeService {
  SecureCodeService({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  final FlutterSecureStorage _storage;

  static const String _customizedKey = 'codes_customized';

  String _hashKey(UserRole role) =>
      role == UserRole.owner ? 'owner_code_hash' : 'employee_code_hash';

  String _saltKey(UserRole role) =>
      role == UserRole.owner ? 'owner_code_salt' : 'employee_code_salt';

  /// Crée les codes par défaut au premier lancement uniquement.
  Future<void> ensureDefaults() async {
    for (final UserRole role in UserRole.values) {
      final String? hash = await _storage.read(key: _hashKey(role));
      if (hash == null || hash.isEmpty) {
        final String code = role == UserRole.owner
            ? AppConstants.defaultOwnerCode
            : AppConstants.defaultEmployeeCode;
        await _writeCode(role, code);
      }
    }
  }

  Future<bool> verify(UserRole role, String code) async {
    final String? storedHash = await _storage.read(key: _hashKey(role));
    final String? salt = await _storage.read(key: _saltKey(role));
    if (storedHash == null || salt == null) return false;
    return _digest(salt, code) == storedHash;
  }

  /// Renvoie le rôle correspondant au code, ou null.
  Future<UserRole?> identify(String code) async {
    // Les deux vérifications sont toujours exécutées.
    final bool isOwner = await verify(UserRole.owner, code);
    final bool isEmployee = await verify(UserRole.employee, code);
    if (isOwner) return UserRole.owner;
    if (isEmployee) return UserRole.employee;
    return null;
  }

  Future<void> changeCode(UserRole role, String code) async {
    await _writeCode(role, code);
    await _storage.write(key: _customizedKey, value: 'true');
  }

  Future<bool> get usingDefaultCodes async {
    final String? customized = await _storage.read(key: _customizedKey);
    return customized != 'true';
  }

  Future<void> resetToDefaults() async {
    await _writeCode(UserRole.owner, AppConstants.defaultOwnerCode);
    await _writeCode(UserRole.employee, AppConstants.defaultEmployeeCode);
    await _storage.delete(key: _customizedKey);
  }

  Future<void> _writeCode(UserRole role, String code) async {
    final String salt = _newSalt();
    await _storage.write(key: _saltKey(role), value: salt);
    await _storage.write(key: _hashKey(role), value: _digest(salt, code));
  }

  String _digest(String salt, String code) {
    return sha256.convert(utf8.encode('$salt:$code')).toString();
  }

  String _newSalt() {
    final Random random = Random.secure();
    final List<int> bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return base64UrlEncode(bytes);
  }
}
