import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';

import '../data/repositories/audit_repository.dart';
import '../data/repositories/client_repository.dart';
import '../data/repositories/document_repository.dart';
import '../data/repositories/material_repository.dart';
import '../data/repositories/note_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/repositories/stock_movement_repository.dart';
import '../data/repositories/synced_repositories.dart';
import '../data/services/pdf_service.dart';
import '../data/services/secure_code_service.dart';
import '../data/services/secure_session_service.dart';
import '../data/services/storage_service.dart';
import '../data/sync/number_range_store.dart';
import '../data/sync/secure_sync_store.dart';
import '../data/sync/sync_api.dart';
import '../data/sync/sync_auth_service.dart';
import '../data/sync/sync_engine.dart';
import '../data/sync/sync_reconciler.dart';
import '../data/sync/sync_remote_applier.dart';
import '../data/sync/sync_session.dart';
import '../data/sync/sync_store.dart';
import '../data/sync/sync_tracker.dart';

final Provider<StorageService> storageProvider = Provider<StorageService>(
  (Ref ref) => StorageService.instance,
);

final Provider<Box<dynamic>> appBoxProvider = Provider<Box<dynamic>>(
  (Ref ref) => ref.watch(storageProvider).app,
);

final Provider<SyncStore> syncStoreProvider = Provider<SyncStore>(
  (Ref ref) => SyncStore(ref.watch(storageProvider)),
);

final Provider<SecureSyncStore> secureSyncStoreProvider =
    Provider<SecureSyncStore>((Ref ref) => SecureSyncStore());

final Provider<SecureSessionService> secureSessionServiceProvider =
    Provider<SecureSessionService>((Ref ref) => SecureSessionService());

final Provider<SyncApi> syncApiProvider = Provider<SyncApi>(
  (Ref ref) => HttpSyncApi(),
);

final Provider<NumberRangeStore> numberRangeStoreProvider =
    Provider<NumberRangeStore>(
  (Ref ref) => NumberRangeStore(ref.watch(appBoxProvider)),
);

final Provider<SyncTracker> syncTrackerProvider = Provider<SyncTracker>(
  (Ref ref) => SyncTracker(
    store: ref.watch(syncStoreProvider),
    role: () => SyncSession.role,
  ),
);

final Provider<MaterialRepository> materialRepositoryProvider =
    Provider<MaterialRepository>(
  (Ref ref) => SyncedMaterialRepository(
    HiveMaterialRepository(ref.watch(storageProvider).materials),
    ref.watch(syncTrackerProvider),
  ),
);

final Provider<ClientRepository> clientRepositoryProvider =
    Provider<ClientRepository>(
  (Ref ref) => SyncedClientRepository(
    HiveClientRepository(ref.watch(storageProvider).clients),
    ref.watch(syncTrackerProvider),
  ),
);

final Provider<DocumentRepository> documentRepositoryProvider =
    Provider<DocumentRepository>(
  (Ref ref) => SyncedDocumentRepository(
    HiveDocumentRepository(ref.watch(storageProvider).documents),
    ref.watch(syncTrackerProvider),
  ),
);

final Provider<NoteRepository> noteRepositoryProvider =
    Provider<NoteRepository>(
  (Ref ref) => SyncedNoteRepository(
    HiveNoteRepository(ref.watch(storageProvider).notes),
    ref.watch(syncTrackerProvider),
  ),
);

final Provider<SettingsRepository> settingsRepositoryProvider =
    Provider<SettingsRepository>(
  (Ref ref) => SyncedSettingsRepository(
    HiveSettingsRepository(ref.watch(storageProvider).settings),
    ref.watch(syncTrackerProvider),
  ),
);

final Provider<AuditRepository> auditRepositoryProvider =
    Provider<AuditRepository>(
  (Ref ref) => SyncedAuditRepository(
    HiveAuditRepository(ref.watch(storageProvider).audit),
    ref.watch(syncTrackerProvider),
  ),
);

final Provider<StockMovementRepository> stockMovementRepositoryProvider =
    Provider<StockMovementRepository>(
  (Ref ref) => SyncedStockMovementRepository(
    HiveStockMovementRepository(ref.watch(storageProvider).movements),
    ref.watch(syncTrackerProvider),
  ),
);

final Provider<SecureCodeService> secureCodeServiceProvider =
    Provider<SecureCodeService>((Ref ref) => SecureCodeService());

final Provider<SyncAuthService> syncAuthServiceProvider =
    Provider<SyncAuthService>(
  (Ref ref) => SyncAuthService(
    api: ref.watch(syncApiProvider),
    secure: ref.watch(secureSyncStoreProvider),
    store: ref.watch(syncStoreProvider),
    ranges: ref.watch(numberRangeStoreProvider),
  ),
);

final Provider<SyncRemoteApplier> syncRemoteApplierProvider =
    Provider<SyncRemoteApplier>(
  (Ref ref) => SyncRemoteApplier(
    store: ref.watch(syncStoreProvider),
    storage: ref.watch(storageProvider),
    secure: ref.watch(secureSyncStoreProvider),
  ),
);

final Provider<SyncReconciler> syncReconcilerProvider =
    Provider<SyncReconciler>(
  (Ref ref) => SyncReconciler(
    store: ref.watch(syncStoreProvider),
    storage: ref.watch(storageProvider),
    tracker: ref.watch(syncTrackerProvider),
  ),
);

final Provider<SyncEngine> syncEngineProvider = Provider<SyncEngine>(
  (Ref ref) => SyncEngine(
    api: ref.watch(syncApiProvider),
    secure: ref.watch(secureSyncStoreProvider),
    store: ref.watch(syncStoreProvider),
    reconciler: ref.watch(syncReconcilerProvider),
    applier: ref.watch(syncRemoteApplierProvider),
    ranges: ref.watch(numberRangeStoreProvider),
    storage: ref.watch(storageProvider),
    settings: ref.watch(settingsRepositoryProvider),
    pdfService: PdfService(),
  ),
);
