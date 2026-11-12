import 'package:hive_flutter/hive_flutter.dart';

import '../../core/constants.dart';
import '../models/models.dart';

/// Initialise Hive et ouvre toutes les boîtes locales.
///
/// Sur Android et Windows les données vivent dans le dossier applicatif ;
/// sur le web, Hive utilise IndexedDB. Aucune connexion n'est requise.
class StorageService {
  StorageService._({
    required this.materials,
    required this.clients,
    required this.documents,
    required this.notes,
    required this.audit,
    required this.movements,
    required this.settings,
    required this.app,
    required this.syncOutbox,
    required this.syncMeta,
    required this.syncConflicts,
    required this.syncPdf,
  });

  static StorageService? _instance;

  static StorageService get instance {
    final StorageService? value = _instance;
    if (value == null) {
      throw StateError('StorageService.init() doit être appelé avant usage.');
    }
    return value;
  }

  final Box<RentalMaterial> materials;
  final Box<Client> clients;
  final Box<RentalDocument> documents;
  final Box<Note> notes;
  final Box<AuditEntry> audit;
  final Box<StockMovement> movements;
  final Box<CompanySettings> settings;
  final Box<dynamic> app;
  final Box<dynamic> syncOutbox;
  final Box<dynamic> syncMeta;
  final Box<dynamic> syncConflicts;
  final Box<dynamic> syncPdf;

  static Future<StorageService> init() async {
    await Hive.initFlutter();
    _registerAdapters();

    final StorageService service = StorageService._(
      materials: await Hive.openBox<RentalMaterial>(HiveBoxes.materials),
      clients: await Hive.openBox<Client>(HiveBoxes.clients),
      documents: await Hive.openBox<RentalDocument>(HiveBoxes.documents),
      notes: await Hive.openBox<Note>(HiveBoxes.notes),
      audit: await Hive.openBox<AuditEntry>(HiveBoxes.audit),
      movements: await Hive.openBox<StockMovement>(HiveBoxes.movements),
      settings: await Hive.openBox<CompanySettings>(HiveBoxes.settings),
      app: await Hive.openBox<dynamic>(HiveBoxes.app),
      syncOutbox: await Hive.openBox<dynamic>(HiveBoxes.syncOutbox),
      syncMeta: await Hive.openBox<dynamic>(HiveBoxes.syncMeta),
      syncConflicts: await Hive.openBox<dynamic>(HiveBoxes.syncConflicts),
      syncPdf: await Hive.openBox<dynamic>(HiveBoxes.syncPdf),
    );

    await service._ensureDefaults();
    _instance = service;
    return service;
  }

  static void _registerAdapters() {
    if (!Hive.isAdapterRegistered(0))
      Hive.registerAdapter(CompanySettingsAdapter());
    if (!Hive.isAdapterRegistered(1))
      Hive.registerAdapter(RentalMaterialAdapter());
    if (!Hive.isAdapterRegistered(2)) Hive.registerAdapter(ClientAdapter());
    if (!Hive.isAdapterRegistered(3))
      Hive.registerAdapter(DocumentLineAdapter());
    if (!Hive.isAdapterRegistered(4)) Hive.registerAdapter(PaymentAdapter());
    if (!Hive.isAdapterRegistered(5)) Hive.registerAdapter(LineReturnAdapter());
    if (!Hive.isAdapterRegistered(6))
      Hive.registerAdapter(DocumentContactAdapter());
    if (!Hive.isAdapterRegistered(7))
      Hive.registerAdapter(RentalDocumentAdapter());
    if (!Hive.isAdapterRegistered(8)) Hive.registerAdapter(NoteAdapter());
    if (!Hive.isAdapterRegistered(9)) Hive.registerAdapter(AuditEntryAdapter());
    if (!Hive.isAdapterRegistered(10))
      Hive.registerAdapter(StockMovementAdapter());
    if (!Hive.isAdapterRegistered(11)) Hive.registerAdapter(PriceModeAdapter());
    if (!Hive.isAdapterRegistered(12))
      Hive.registerAdapter(DocumentTypeAdapter());
    if (!Hive.isAdapterRegistered(13))
      Hive.registerAdapter(DocumentStatusAdapter());
    if (!Hive.isAdapterRegistered(14))
      Hive.registerAdapter(ClientTypeAdapter());
    if (!Hive.isAdapterRegistered(15)) Hive.registerAdapter(UserRoleAdapter());
    if (!Hive.isAdapterRegistered(16))
      Hive.registerAdapter(StockMovementTypeAdapter());
  }

  Future<void> _ensureDefaults() async {
    if (settings.get('company') == null) {
      await settings.put('company', CompanySettings());
    }
  }

  /// Utilisé par les Paramètres pour repartir d'une base vide.
  Future<void> clearBusinessData() async {
    await materials.clear();
    await clients.clear();
    await documents.clear();
    await notes.clear();
    await audit.clear();
    await movements.clear();
    await settings.clear();
    await syncOutbox.clear();
    await syncMeta.clear();
    await syncConflicts.clear();
    await syncPdf.clear();
    await settings.put('company', CompanySettings());
  }

  Future<void> close() async {
    await Hive.close();
  }
}
