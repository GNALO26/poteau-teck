import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config/sync_config.dart';
import '../data/sync/secure_sync_store.dart';
import '../data/sync/sync_auth_service.dart';
import '../data/sync/sync_engine.dart';
import '../data/sync/sync_events.dart';
import '../data/sync/sync_models.dart';
import '../data/sync/sync_session.dart';
import '../data/sync/sync_store.dart';
import 'auth_provider.dart';
import 'storage_providers.dart';

class SyncStatus {
  const SyncStatus({
    required this.enabled,
    this.busy = false,
    this.needsLogin = false,
    this.lastSyncAt,
    this.pending = 0,
    this.dead = 0,
    this.conflicts = 0,
    this.error,
    this.codePolicy = const SyncCodePolicy(),
  });

  final bool enabled;
  final bool busy;
  final bool needsLogin;
  final DateTime? lastSyncAt;
  final int pending;
  final int dead;
  final int conflicts;
  final String? error;
  final SyncCodePolicy codePolicy;

  bool get isLocal => !enabled;

  SyncStatus copyWith({
    bool? enabled,
    bool? busy,
    bool? needsLogin,
    DateTime? lastSyncAt,
    int? pending,
    int? dead,
    int? conflicts,
    String? error,
    bool clearError = false,
    SyncCodePolicy? codePolicy,
  }) {
    return SyncStatus(
      enabled: enabled ?? this.enabled,
      busy: busy ?? this.busy,
      needsLogin: needsLogin ?? this.needsLogin,
      lastSyncAt: lastSyncAt ?? this.lastSyncAt,
      pending: pending ?? this.pending,
      dead: dead ?? this.dead,
      conflicts: conflicts ?? this.conflicts,
      error: clearError ? null : (error ?? this.error),
      codePolicy: codePolicy ?? this.codePolicy,
    );
  }
}

class SyncNotifier extends StateNotifier<SyncStatus> {
  SyncNotifier(
    this._engine,
    this._store,
    this._auth,
    this._secure,
  ) : super(SyncStatus(enabled: SyncConfig.enabled)) {
    _subscription = SyncEvents.mutations.listen((_) => _schedule());
    unawaited(refresh());
  }

  final SyncEngine _engine;
  final SyncStore _store;
  final SyncAuthService _auth;
  final SecureSyncStore _secure;

  StreamSubscription<void>? _subscription;
  Timer? _debounce;
  Timer? _periodic;
  Timer? _retry;
  int _retryAttempt = 0;

  void start() {
    if (!SyncConfig.enabled) return;

    _periodic ??= Timer.periodic(
      const Duration(minutes: 5),
      (_) => unawaited(syncNow()),
    );

    unawaited(refresh());
    unawaited(syncNow());
  }

  void _schedule() {
    if (!SyncConfig.enabled) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 2), () {
      unawaited(syncNow());
    });
  }

  Future<void> syncNow() async {
    if (!SyncConfig.enabled || state.busy) return;

    state = state.copyWith(busy: true, clearError: true);

    final SyncReport report = await _engine.syncNow();

    await refresh();

    state = state.copyWith(
      busy: false,
      needsLogin: report.needsLogin,
      error: report.error ?? _store.lastError,
      clearError: report.error == null && _store.lastError == null,
    );

    if (report.success && state.pending == 0 && state.error == null) {
      _resetRetry();
    } else if (!report.needsLogin && !report.disabled) {
      _scheduleRetry();
    }
  }

  void _scheduleRetry() {
    _retry?.cancel();
    final int seconds = 20 * (1 << _retryAttempt.clamp(0, 4));
    final int capped = seconds > 300 ? 300 : seconds;
    _retryAttempt++;
    _retry = Timer(Duration(seconds: capped), () {
      unawaited(syncNow());
    });
  }

  void _resetRetry() {
    _retry?.cancel();
    _retry = null;
    _retryAttempt = 0;
  }

  Future<void> refresh() async {
    if (!SyncConfig.enabled) {
      state = state.copyWith(enabled: false);
      return;
    }

    final String role = await _secure.role() ?? SyncSession.role;
    final bool canPushAll = role == 'owner';
    final String? rawLastSync = _store.lastSyncAt;
    final SyncCodePolicy policy = await _auth.policy;
    final bool hasSession = await _auth.hasSession;

    state = state.copyWith(
      enabled: true,
      pending: _store.pendingCount(canPushAll: canPushAll),
      dead: _store.deadCount,
      conflicts: _store.unresolvedConflictCount,
      lastSyncAt:
          rawLastSync == null ? null : DateTime.tryParse(rawLastSync)?.toLocal(),
      error: _store.lastError,
      needsLogin: !hasSession,
      codePolicy: policy,
    );
  }

  Future<String?> changeCode({
    required String role,
    required String currentCode,
    required String newCode,
  }) async {
    final SyncCodeChangeResult result = await _auth.changeCode(
      role: role,
      currentCode: currentCode,
      newCode: newCode,
    );

    await refresh();
    return result.error;
  }

  Future<String?> resetCodes({
    required String role,
    required String currentCode,
  }) async {
    final SyncCodeChangeResult result = await _auth.resetCode(
      role: role,
      currentCode: currentCode,
    );

    await refresh();
    return result.error;
  }

  Future<SyncUsersResult> fetchUsers() => _auth.fetchUsers();

  Future<String?> createEmployee({
    required String name,
    required String code,
  }) async {
    final SyncCodeChangeResult result = await _auth.createEmployee(
      name: name,
      code: code,
    );

    await refresh();
    return result.error;
  }

  Future<String?> updateEmployee({
    required String userId,
    String? name,
    bool? isActive,
  }) async {
    final SyncCodeChangeResult result = await _auth.updateEmployee(
      userId: userId,
      name: name,
      isActive: isActive,
    );

    await refresh();
    return result.error;
  }

  Future<String?> updateEmployeeCode({
    required String userId,
    required String currentCode,
    required String newCode,
  }) async {
    final SyncCodeChangeResult result = await _auth.updateEmployeeCode(
      userId: userId,
      currentCode: currentCode,
      newCode: newCode,
    );

    await refresh();
    return result.error;
  }

  Future<void> retryDead() async {
    await _store.retryDeadOperations();
    await refresh();
    await syncNow();
  }

  Future<void> discardDead() async {
    await _store.discardDeadOperations();
    await refresh();
  }

  Future<void> resolveConflict(String id) async {
    await _store.resolveConflict(id);
    await refresh();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _periodic?.cancel();
    _retry?.cancel();
    _subscription?.cancel();
    super.dispose();
  }
}

final StateNotifierProvider<SyncNotifier, SyncStatus> syncProvider =
    StateNotifierProvider<SyncNotifier, SyncStatus>(
  (Ref ref) => SyncNotifier(
    ref.watch(syncEngineProvider),
    ref.watch(syncStoreProvider),
    ref.watch(syncAuthServiceProvider),
    ref.watch(secureSyncStoreProvider),
  ),
);

final FutureProvider<String> syncDeviceIdProvider = FutureProvider<String>(
  (Ref ref) => ref.watch(secureSyncStoreProvider).deviceId(),
);

/// Démarre la synchronisation à l'ouverture de l'application et au retour au
/// premier plan.
class SyncLifecycle extends ConsumerStatefulWidget {
  const SyncLifecycle({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<SyncLifecycle> createState() => _SyncLifecycleState();
}

class _SyncLifecycleState extends ConsumerState<SyncLifecycle>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(syncProvider.notifier).start();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(ref.read(authProvider.notifier).checkSessionValidity());
      unawaited(ref.read(syncProvider.notifier).syncNow());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
