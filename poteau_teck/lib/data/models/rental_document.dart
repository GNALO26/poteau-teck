import 'dart:math' as math;

import 'package:hive/hive.dart';

import '../../core/utils/date_utils.dart';
import 'document_contact.dart';
import 'document_line.dart';
import 'enums.dart';
import 'payment.dart';

part 'rental_document.g.dart';

/// Facture ou devis. Les deux partagent le même modèle ; le devis ne
/// touche jamais au stock et n'entre pas dans les bilans.
@HiveType(typeId: 7)
class RentalDocument {
  RentalDocument({
    this.id = '',
    this.type = DocumentType.invoice,
    this.number = '',
    this.clientId,
    this.clientName = '',
    this.clientType = ClientType.individual,
    this.clientIfu,
    this.clientPhone,
    this.clientWhatsapp,
    this.site,
    DateTime? departureDate,
    DateTime? plannedReturnDate,
    this.slabDate,
    this.transport,
    this.contractEnabled = false,
    this.contractText,
    this.otherInfo,
    this.deposit = 0,
    this.discount = 0,
    this.status = DocumentStatus.open,
    this.validUntil,
    this.originDocumentId,
    this.createdBy = '',
    DateTime? createdAt,
    this.closedAt,
    this.isDeleted = false,
    this.stockToVerify = false,
    List<DocumentContact>? contacts,
    List<DocumentLine>? lines,
    List<Payment>? payments,
  })  : departureDate = departureDate ?? DateTime.now(),
        plannedReturnDate = plannedReturnDate ??
            DateTime(
              DateTime.now().year,
              DateTime.now().month,
              DateTime.now().day + 24,
            ),
        createdAt = createdAt ?? DateTime.now(),
        contacts = contacts ?? <DocumentContact>[],
        lines = lines ?? <DocumentLine>[],
        payments = payments ?? <Payment>[];

  @HiveField(0)
  String id;

  @HiveField(1)
  DocumentType type;

  @HiveField(2)
  String number;

  @HiveField(3)
  String? clientId;

  @HiveField(4)
  String clientName;

  @HiveField(5)
  ClientType clientType;

  @HiveField(6)
  String? clientIfu;

  @HiveField(7)
  String? clientPhone;

  @HiveField(8)
  String? clientWhatsapp;

  @HiveField(9)
  String? site;

  @HiveField(10)
  DateTime departureDate;

  @HiveField(11)
  DateTime plannedReturnDate;

  @HiveField(12)
  DateTime? slabDate;

  @HiveField(13)
  String? transport;

  @HiveField(14)
  bool contractEnabled;

  @HiveField(15)
  String? contractText;

  @HiveField(16)
  String? otherInfo;

  /// Caution : information seulement, jamais déduite des totaux.
  @HiveField(17)
  int deposit;

  /// Remise en FCFA.
  @HiveField(18)
  int discount;

  @HiveField(19)
  DocumentStatus status;

  /// Devis : date de validité (départ + 30 jours par défaut).
  @HiveField(20)
  DateTime? validUntil;

  /// Devis d'origine lorsqu'un devis a été transformé en facture.
  @HiveField(21)
  String? originDocumentId;

  @HiveField(22)
  String createdBy;

  @HiveField(23)
  DateTime createdAt;

  @HiveField(24)
  DateTime? closedAt;

  /// Suppression douce : le document disparaît des listes mais reste
  /// dans les bilans et le stock.
  @HiveField(25)
  bool isDeleted;

  /// Facture marquée « stock à vérifier » (conflit hors ligne, réservé
  /// au futur backend ; le champ est prêt).
  @HiveField(26)
  bool stockToVerify;

  @HiveField(27)
  List<DocumentContact> contacts;

  @HiveField(28)
  List<DocumentLine> lines;

  @HiveField(29)
  List<Payment> payments;

  bool get isInvoice => type == DocumentType.invoice;

  bool get isQuote => type == DocumentType.quote;

  bool get isOpen => status == DocumentStatus.open;

  bool get isClosed => status == DocumentStatus.closed;

  bool get isDeletedSoftly => isDeleted;

  bool get hasStockWarning => stockToVerify;

  int get totalAmount {
    return lines.fold<int>(
        0, (int sum, DocumentLine line) => sum + line.amount);
  }

  int get payableAmount => math.max(0, totalAmount - discount);

  int get paidAmount {
    return payments.fold<int>(
        0, (int sum, Payment payment) => sum + payment.amount);
  }

  /// Peut être négatif en cas de trop-perçu ; l'interface bloque ce cas.
  int get balanceDue => payableAmount - paidAmount;

  int get durationDays =>
      AppDate.contractDuration(departureDate, plannedReturnDate);

  DateTime? get twentyFirstDay => AppDate.twentyFirstDay(slabDate);

  String get clientDisplayName =>
      clientName.trim().isEmpty ? 'Client non renseigné' : clientName.trim();

  String get siteDisplayName {
    final String value = (site ?? '').trim();
    return value.isEmpty ? '–' : value;
  }

  String get numberDisplay => number.trim().isEmpty ? 'APERÇU' : number;

  List<DocumentLine> get unreturnedLines => lines
      .where((DocumentLine line) => !line.sold && line.remainingQuantity > 0)
      .toList(growable: false);

  /// Vrai s'il reste du matériel loué à suivre (hors prestations et ventes).
  bool get hasRentals =>
      lines.any((DocumentLine line) => line.materialId != null && !line.sold);

  bool get hasUnreturned => unreturnedLines.isNotEmpty;

  bool get allReturned => unreturnedLines.isEmpty;

  int get unreturnedPieces {
    return unreturnedLines.fold<int>(
      0,
      (int sum, DocumentLine line) => sum + line.remainingQuantity,
    );
  }

  int get returnedPieces {
    return lines.fold<int>(
      0,
      (int sum, DocumentLine line) => sum + line.returnedQuantity,
    );
  }

  bool isLate(DateTime now) {
    if (!isInvoice || !isOpen || !hasUnreturned) return false;
    return AppDate.day(now).isAfter(AppDate.day(plannedReturnDate));
  }

  bool isTwentyFirstDayReached(DateTime now) {
    final DateTime? alertDay = twentyFirstDay;
    if (!isInvoice || !isOpen || alertDay == null || !hasUnreturned) {
      return false;
    }
    return !AppDate.day(now).isBefore(AppDate.day(alertDay));
  }

  bool get canClose => isOpen && allReturned && balanceDue <= 0;

  bool get isQuoteExpired {
    if (!isQuote || validUntil == null) return false;
    return AppDate.day(DateTime.now()).isAfter(AppDate.day(validUntil!));
  }

  /// Copie profonde pour l'édition (mêmes identifiants).
  RentalDocument copy() {
    return RentalDocument(
      id: id,
      type: type,
      number: number,
      clientId: clientId,
      clientName: clientName,
      clientType: clientType,
      clientIfu: clientIfu,
      clientPhone: clientPhone,
      clientWhatsapp: clientWhatsapp,
      site: site,
      departureDate: departureDate,
      plannedReturnDate: plannedReturnDate,
      slabDate: slabDate,
      transport: transport,
      contractEnabled: contractEnabled,
      contractText: contractText,
      otherInfo: otherInfo,
      deposit: deposit,
      discount: discount,
      status: status,
      validUntil: validUntil,
      originDocumentId: originDocumentId,
      createdBy: createdBy,
      createdAt: createdAt,
      closedAt: closedAt,
      isDeleted: isDeleted,
      stockToVerify: stockToVerify,
      contacts: contacts
          .map((DocumentContact contact) => DocumentContact(
                role: contact.role,
                name: contact.name,
                phone: contact.phone,
              ))
          .toList(),
      lines: lines
          .map((DocumentLine line) => line.copyWith(
                returns: line.returns
                    .map((LineReturn item) => LineReturn(
                          id: item.id,
                          quantity: item.quantity,
                          date: item.date,
                          userName: item.userName,
                        ))
                    .toList(),
              ))
          .toList(),
      payments: payments
          .map((Payment payment) => Payment(
                id: payment.id,
                amount: payment.amount,
                date: payment.date,
                userName: payment.userName,
              ))
          .toList(),
    );
  }

  /// Copie destinée à la transformation devis ↔ facture.
  ///
  /// Les paiements et retours sont remis à zéro et chaque entité reçoit
  /// de nouveaux identifiants (fournis par [newId]).
  RentalDocument duplicateAs({
    required DocumentType type,
    required String number,
    required String createdBy,
    required String Function() newId,
    required DateTime now,
    bool keepOrigin = true,
  }) {
    final List<DocumentLine> copiedLines = lines.map((DocumentLine line) {
      return DocumentLine(
        id: newId(),
        materialId: line.materialId,
        designation: line.designation,
        detail: line.detail,
        quantity: line.quantity,
        priceMode: line.priceMode,
        unitPrice: line.unitPrice,
        days: line.days,
        periodLabel: line.periodLabel,
        sold: line.sold,
        returns: <LineReturn>[],
      );
    }).toList();

    return RentalDocument(
      id: newId(),
      type: type,
      number: number,
      clientId: clientId,
      clientName: clientName,
      clientType: clientType,
      clientIfu: clientIfu,
      clientPhone: clientPhone,
      clientWhatsapp: clientWhatsapp,
      site: site,
      departureDate: departureDate,
      plannedReturnDate: plannedReturnDate,
      slabDate: slabDate,
      transport: transport,
      contractEnabled: contractEnabled,
      contractText: contractText,
      otherInfo: otherInfo,
      deposit: deposit,
      discount: discount,
      status: DocumentStatus.open,
      validUntil: type == DocumentType.quote ? AppDate.addDays(now, 30) : null,
      originDocumentId: keepOrigin ? id : originDocumentId,
      createdBy: createdBy,
      createdAt: now,
      closedAt: null,
      isDeleted: false,
      stockToVerify: false,
      contacts: contacts
          .map((DocumentContact contact) => DocumentContact(
                role: contact.role,
                name: contact.name,
                phone: contact.phone,
              ))
          .toList(),
      lines: copiedLines,
      payments: <Payment>[],
    );
  }
}
