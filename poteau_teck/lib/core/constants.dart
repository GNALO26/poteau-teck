/// Constantes globales de l'application Poteau Teck.
abstract final class AppConstants {
  static const String appName = 'Poteau Teck';
  static const String appVersion = '1.0.0';

  static const String companyName = 'ETS POTEAU TECK';
  static const String companyActivities =
      'Location de matériels de construction · Vente de bois de teck';
  static const String companyAddress =
      'Savè, Maison Klébo, en face de Von Cavèca · Bénin';
  static const String companyPhone1 = '+229 97 12 34 56';
  static const String companyPhone2 = '+229 96 78 90 12';
  static const String companyEmail = 'poteautek@gmail.com';
  static const String companyRccm = 'RB/ABC/2024/A/12345';
  static const String companyIfu = '3202501234567';
  static const String defaultFooter = 'Merci de votre confiance.';
  static const String defaultContractText =
      'Le locataire est responsable du matériel loué en cas de vol, de casse ou de perte. '
      'Il s\'engage à le restituer en bon état et dans les délais convenus. '
      'Tout matériel endommagé ou perdu sera facturé à 2 200 F CFA par planche et '
      '1 000 F CFA par chandelle. Tout retard entraîne un supplément de paiement. '
      'En cas de perte du présent document, le propriétaire reste en droit de se '
      'référer à ses registres.';

  /// Codes d'accès initiaux (modifiables dans les Paramètres).
  static const String defaultOwnerCode = '1234';
  static const String defaultEmployeeCode = '5678';

  static const int codeMinLength = 4;
  static const int codeMaxLength = 8;
  static const int maxLoginAttempts = 5;
  static const Duration lockoutDuration = Duration(seconds: 30);

  /// Durée de validité d'une session ouverte sur l'appareil (7 jours).
  static const Duration sessionTimeout = Duration(days: 7);

  static const int quoteValidityDays = 30;
  static const int slabAlertDays = 21;

  static const String ownerNameDefault = 'Armel';
  static const String employeeNameDefault = 'Employé';
}

/// Chemins de navigation (go_router).
abstract final class AppRoutes {
  static const String splash = '/splash';
  static const String login = '/login';
  static const String home = '/home';
  static const String locations = '/documents/locations';
  static const String quotes = '/documents/devis';
  static const String documents = '/documents';
  static const String newDocument = '/document/new';
  static const String documentDetail = '/document';
  static const String documentEdit = '/document/edit';
  static const String documentPdf = '/document/pdf';
  static const String documentHistory = '/document/history';
  static const String preview = '/preview';
  static const String previewPdf = '/preview/pdf';
  static const String materials = '/materials';
  static const String clients = '/clients';
  static const String notes = '/notes';
  static const String alerts = '/alerts';
  static const String bilans = '/bilans';
  static const String settings = '/settings';
  static const String accessCodes = '/settings/codes';
}

/// Noms des boîtes Hive.
abstract final class HiveBoxes {
  static const String materials = 'materials';
  static const String clients = 'clients';
  static const String documents = 'documents';
  static const String notes = 'notes';
  static const String audit = 'audit_entries';
  static const String movements = 'stock_movements';
  static const String settings = 'settings';
  static const String app = 'app';
  static const String syncOutbox = 'sync_outbox';
  static const String syncMeta = 'sync_meta';
  static const String syncConflicts = 'sync_conflicts';
  static const String syncPdf = 'sync_pdf';
}
