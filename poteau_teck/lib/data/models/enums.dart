import 'package:hive/hive.dart';

part 'enums.g.dart';

/// Mode de prix d'une ligne de facture.
@HiveType(typeId: 11)
enum PriceMode {
  @HiveField(0)
  day,
  @HiveField(1)
  unit,
  @HiveField(2)
  fixed,
}

extension PriceModeX on PriceMode {
  String get label => switch (this) {
        PriceMode.day => 'Par jour',
        PriceMode.unit => 'Prix unitaire',
        PriceMode.fixed => 'Prix fixe',
      };

  String get shortLabel => switch (this) {
        PriceMode.day => 'Jour',
        PriceMode.unit => 'Unitaire',
        PriceMode.fixed => 'Fixe',
      };

  String get priceFieldLabel => switch (this) {
        PriceMode.day => 'Prix par jour (FCFA)',
        PriceMode.unit => 'Prix unitaire (FCFA)',
        PriceMode.fixed => 'Prix fixe (FCFA)',
      };

  String get periodFieldLabel => switch (this) {
        PriceMode.day => 'Nombre de jours',
        PriceMode.unit => 'Période (texte libre)',
        PriceMode.fixed => 'Période (texte libre)',
      };
}

/// Nature du document.
@HiveType(typeId: 12)
enum DocumentType {
  @HiveField(0)
  invoice,
  @HiveField(1)
  quote,
}

extension DocumentTypeX on DocumentType {
  String get label => this == DocumentType.invoice ? 'Facture' : 'Devis';

  String get plural => this == DocumentType.invoice ? 'Factures' : 'Devis';

  String get documentTitle =>
      this == DocumentType.invoice ? 'FACTURE' : 'DEVIS';

  String get prefix => this == DocumentType.invoice ? 'FAC' : 'DEV';

  String get segment => this == DocumentType.invoice ? 'locations' : 'devis';

  /// Valeur du paramètre `?type=` pour la création d'un document.
  String get queryValue => this == DocumentType.invoice ? 'invoice' : 'quote';

  bool get isInvoice => this == DocumentType.invoice;

  bool get isQuote => this == DocumentType.quote;

  static DocumentType fromQuery(String? value) =>
      value == 'quote' ? DocumentType.quote : DocumentType.invoice;
}

/// Cycle de vie d'un document.
@HiveType(typeId: 13)
enum DocumentStatus {
  @HiveField(0)
  open,
  @HiveField(1)
  closed,
}

extension DocumentStatusX on DocumentStatus {
  String get label => this == DocumentStatus.open ? 'Ouverte' : 'Fermée';
}

/// Type de client.
@HiveType(typeId: 14)
enum ClientType {
  @HiveField(0)
  individual,
  @HiveField(1)
  company,
}

extension ClientTypeX on ClientType {
  String get label =>
      this == ClientType.individual ? 'Particulier' : 'Entreprise';

  String get documentLabel =>
      this == ClientType.individual ? 'Particulier' : 'Entreprise';
}

/// Rôle de la personne connectée.
@HiveType(typeId: 15)
enum UserRole {
  @HiveField(0)
  owner,
  @HiveField(1)
  employee,
}

extension UserRoleX on UserRole {
  String get label => this == UserRole.owner ? 'Propriétaire' : 'Employé';

  bool get isOwner => this == UserRole.owner;

  String get initial => this == UserRole.owner ? 'A' : 'E';
}

/// Nature d'un mouvement de stock (journal informatif).
@HiveType(typeId: 16)
enum StockMovementType {
  @HiveField(0)
  out,
  @HiveField(1)
  returned,
  @HiveField(2)
  sale,
  @HiveField(3)
  adjustment,
}

extension StockMovementTypeX on StockMovementType {
  String get label => switch (this) {
        StockMovementType.out => 'Sortie',
        StockMovementType.returned => 'Retour',
        StockMovementType.sale => 'Vente',
        StockMovementType.adjustment => 'Ajustement',
      };
}
