import 'package:flutter/foundation.dart';

/// Configuration de la synchronisation, fournie au build :
/// `--dart-define=SYNC_BASE_URL=https://api.exemple.bj/api/v1`.
///
/// Une URL vide laisse l'application en mode 100 % local, sans aucun appel
/// réseau.
abstract final class SyncConfig {
  static const String _raw =
      String.fromEnvironment('SYNC_BASE_URL', defaultValue: '');

  static bool get enabled => _raw.trim().isNotEmpty;

  static String get baseUrl {
    final String value = _raw.trim();
    if (value.isEmpty) return '';
    return value.endsWith('/')
        ? value.substring(0, value.length - 1)
        : value;
  }

  static String get platform => kIsWeb ? 'web' : defaultTargetPlatform.name;
}
