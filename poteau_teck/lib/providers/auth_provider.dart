import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config/sync_config.dart';
import '../core/constants.dart';
import '../data/models/app_user.dart';
import '../data/models/enums.dart';
import '../data/services/secure_code_service.dart';
import '../data/services/secure_session_service.dart';
import '../data/sync/sync_auth_service.dart';
import '../data/sync/sync_events.dart';
import '../data/sync/sync_models.dart';
import '../data/sync/sync_session.dart';
import 'storage_providers.dart';

class AuthState {
  const AuthState({
    this.user,
    this.busy = false,
    this.error,
    this.failedAttempts = 0,
    this.lockedUntil,
    this.restoring = false,
  });

  final AppUser? user;
  final bool busy;
  final String? error;
  final int failedAttempts;
  final DateTime? lockedUntil;

  /// Vrai pendant la lecture de la session enregistrée au démarrage.
  final bool restoring;

  bool get isAuthenticated => user != null;

  bool get isOwner => user?.isOwner ?? false;

  bool isLocked(DateTime now) =>
      lockedUntil != null && now.isBefore(lockedUntil!);

  int remainingSeconds(DateTime now) {
    if (lockedUntil == null) return 0;
    final int seconds = lockedUntil!.difference(now).inSeconds;
    return seconds < 0 ? 0 : seconds;
  }

  AuthState copyWith({
    AppUser? user,
    bool clearUser = false,
    bool? busy,
    String? error,
    bool clearError = false,
    int? failedAttempts,
    DateTime? lockedUntil,
    bool clearLock = false,
    bool? restoring,
  }) {
    return AuthState(
      user: clearUser ? null : (user ?? this.user),
      busy: busy ?? this.busy,
      error: clearError ? null : (error ?? this.error),
      failedAttempts: failedAttempts ?? this.failedAttempts,
      lockedUntil: clearLock ? null : (lockedUntil ?? this.lockedUntil),
      restoring: restoring ?? this.restoring,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier(this._codes, this._syncAuth, this._session)
      : super(const AuthState(restoring: true)) {
    unawaited(_restoreSession());
  }

  final SecureCodeService _codes;
  final SyncAuthService _syncAuth;
  final SecureSessionService _session;
  Timer? _expiryTimer;

  Future<void> _restoreSession() async {
    try {
      final AuthSession? session = await _session.restore();
      if (!mounted) return;

      if (session != null) {
        SyncSession.role = session.user.role.name;
        _scheduleExpiry(session.expiresAt);
        state = AuthState(user: session.user);
        SyncEvents.notifyMutation();
        return;
      }

      state = const AuthState();
    } catch (_) {
      if (mounted) state = const AuthState();
    }
  }

  /// Vérifie la session au retour au premier plan (expiration après 7 jours).
  Future<void> checkSessionValidity() async {
    if (!mounted || state.restoring || !state.isAuthenticated) return;

    final AuthSession? session = await _session.restore();
    if (!mounted) return;

    if (session == null) {
      await _expireSession();
      return;
    }

    _scheduleExpiry(session.expiresAt);
  }

  Future<void> login(String code) async {
    if (state.busy) return;

    final DateTime now = DateTime.now();
    if (state.isLocked(now)) {
      state = state.copyWith(
        error:
            'Trop d\'essais. Réessayez dans ${state.remainingSeconds(now) + 1} s.',
      );
      return;
    }

    final String value = code.trim();
    if (value.isEmpty) {
      state = state.copyWith(error: 'Saisissez votre code d\'accès.');
      return;
    }

    state = state.copyWith(
      busy: true,
      clearError: true,
      clearLock: state.lockedUntil != null,
    );

    try {
      if (SyncConfig.enabled) {
        final SyncLoginOutcome outcome = await _syncAuth.login(value);

        if (outcome.success) {
          final UserRole role = UserRole.values.firstWhere(
            (UserRole candidate) => candidate.name == outcome.role,
            orElse: () => UserRole.owner,
          );
          await _authenticate(
            role,
            id: outcome.userId ?? '',
            name: outcome.name ?? '',
          );
          return;
        }

        if (!outcome.offline) {
          _registerFailure(outcome.error ?? 'Code incorrect.');
          return;
        }

        if (!(await _syncAuth.codesSynced)) {
          if (!mounted) return;
          state = state.copyWith(
            busy: false,
            error: 'Première connexion sur cet appareil : connectez-vous à '
                'internet pour récupérer vos codes, puis réessayez.',
          );
          return;
        }

        final OfflineCode? synced = await _syncAuth.identifyOffline(value);
        if (!mounted) return;

        if (synced != null) {
          final UserRole role = UserRole.values.firstWhere(
            (UserRole candidate) => candidate.name == synced.role,
            orElse: () => UserRole.employee,
          );
          await _authenticate(role, id: synced.id, name: synced.name);
          return;
        }

        // Compatibilité avec une installation antérieure : les empreintes
        // de rôle historiques restent valables jusqu'à la prochaine synchro.
        final UserRole? legacyRole = await _codes.identify(value);
        if (!mounted) return;
        if (legacyRole != null) {
          await _authenticate(legacyRole);
          return;
        }

        _registerFailure('Code incorrect.');
        return;
      }

      await _codes.ensureDefaults();
      final UserRole? role = await _codes.identify(value);
      if (!mounted) return;

      if (role == null) {
        _registerFailure('Code incorrect.');
        return;
      }

      await _authenticate(role);
    } catch (_) {
      if (!mounted) return;
      state = state.copyWith(
        busy: false,
        error: 'Connexion impossible. Vérifiez le stockage sécurisé.',
      );
    }
  }

  Future<void> _authenticate(
    UserRole role, {
    String id = '',
    String name = '',
  }) async {
    SyncSession.role = role.name;
    final AppUser user = AppUser(role: role, id: id, name: name);
    DateTime expiresAt =
        DateTime.now().toUtc().add(AppConstants.sessionTimeout);

    try {
      final AuthSession session = await _session.saveSession(
        user: user,
        duration: AppConstants.sessionTimeout,
      );
      expiresAt = session.expiresAt;
    } catch (_) {
      // Si le stockage sécurisé échoue, la session reste ouverte pour cette
      // exécution ; l'utilisateur devra se reconnecter au prochain démarrage.
    }

    if (!mounted) return;
    _scheduleExpiry(expiresAt);
    state = AuthState(user: user);
    SyncEvents.notifyMutation();
  }

  void _scheduleExpiry(DateTime expiresAt) {
    _expiryTimer?.cancel();
    _expiryTimer = null;

    final Duration remaining =
        expiresAt.toUtc().difference(DateTime.now().toUtc());

    if (remaining <= Duration.zero) {
      unawaited(_expireSession());
      return;
    }

    _expiryTimer = Timer(remaining, () {
      unawaited(_expireSession());
    });
  }

  Future<void> _expireSession() async {
    _expiryTimer?.cancel();
    _expiryTimer = null;
    try {
      await _session.clear();
    } catch (_) {
      // La session est retirée de l'état quoi qu'il arrive.
    }
    SyncSession.role = UserRole.owner.name;
    if (mounted) state = const AuthState();
  }

  void _registerFailure(String message) {
    final int attempts = state.failedAttempts + 1;

    if (attempts >= AppConstants.maxLoginAttempts) {
      final DateTime until =
          DateTime.now().add(AppConstants.lockoutDuration);
      state = state.copyWith(
        busy: false,
        failedAttempts: 0,
        lockedUntil: until,
        error: 'Trop d\'essais. Réessayez dans '
            '${AppConstants.lockoutDuration.inSeconds} secondes.',
      );
      return;
    }

    final int left = AppConstants.maxLoginAttempts - attempts;
    state = state.copyWith(
      busy: false,
      failedAttempts: attempts,
      error: '$message '
          '${left > 1 ? '$left essais restants' : '1 essai restant'}.',
    );
  }

  void logout() {
    _expiryTimer?.cancel();
    _expiryTimer = null;
    unawaited(_syncAuth.logout());
    unawaited(_session.clear());
    SyncSession.role = UserRole.owner.name;
    state = const AuthState();
  }

  void clearError() {
    if (state.error != null) state = state.copyWith(clearError: true);
  }

  @override
  void dispose() {
    _expiryTimer?.cancel();
    super.dispose();
  }
}

final StateNotifierProvider<AuthNotifier, AuthState> authProvider =
    StateNotifierProvider<AuthNotifier, AuthState>(
  (Ref ref) => AuthNotifier(
    ref.watch(secureCodeServiceProvider),
    ref.watch(syncAuthServiceProvider),
    ref.watch(secureSessionServiceProvider),
  ),
);

final AutoDisposeFutureProvider<bool> usingDefaultCodesProvider =
    FutureProvider.autoDispose<bool>(
  (Ref ref) => ref.watch(secureCodeServiceProvider).usingDefaultCodes,
);
