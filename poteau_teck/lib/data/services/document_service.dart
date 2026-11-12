import 'package:uuid/uuid.dart';

import '../../core/constants.dart';
import '../../core/utils/currency.dart';
import '../../core/utils/date_utils.dart';
import '../../core/utils/result.dart';
import '../models/models.dart';
import '../repositories/document_repository.dart';
import '../repositories/material_repository.dart';
import '../repositories/stock_movement_repository.dart';
import 'audit_service.dart';
import 'number_service.dart';
import 'stock_service.dart';

/// Orchestre les règles métier des factures et devis :
/// validation, stock, paiements, retours, fermeture, transformations et journal.
class DocumentService {
  DocumentService({
    required DocumentRepository documents,
    required MaterialRepository materials,
    required StockMovementRepository movements,
    required AuditService audit,
    required NumberService numbers,
    required StockService stock,
  })  : _documents = documents,
        _materials = materials,
        _movements = movements,
        _audit = audit,
        _numbers = numbers,
        _stock = stock;

  final DocumentRepository _documents;
  final MaterialRepository _materials;
  final StockMovementRepository _movements;
  final AuditService _audit;
  final NumberService _numbers;
  final StockService _stock;
  final Uuid _uuid = const Uuid();

  List<RentalMaterial> get _allMaterials =>
      _materials.getAll(includeInactive: true);

  List<RentalDocument> get _allDocuments =>
      _documents.getAll(includeDeleted: true);

  RentalDocument _fresh(RentalDocument document) =>
      _documents.findById(document.id) ?? document;

  /// Contrôles communs, exécutés à la création comme à la modification.
  Result<void> validateDraft(
    RentalDocument draft, {
    String? excludingDocumentId,
  }) {
    if (draft.clientName.trim().isEmpty) {
      return const Err<void>('Indiquez le nom du client.');
    }
    if (draft.lines.isEmpty) {
      return const Err<void>('Ajoutez au moins une ligne.');
    }
    if (AppDate.day(draft.plannedReturnDate)
        .isBefore(AppDate.day(draft.departureDate))) {
      return const Err<void>(
        'La date de retour ne peut pas précéder la date de départ.',
      );
    }
    if (draft.discount < 0 || draft.deposit < 0) {
      return const Err<void>('La remise et la caution doivent être positives.');
    }
    if (draft.discount > draft.totalAmount) {
      return const Err<void>(
          'La remise ne peut pas dépasser le montant total.');
    }

    final Set<String> materialIds =
        _allMaterials.map((RentalMaterial item) => item.id).toSet();

    for (final DocumentLine line in draft.lines) {
      if (line.designation.trim().isEmpty) {
        return const Err<void>('Chaque ligne doit avoir une désignation.');
      }
      if (line.quantity <= 0) {
        return const Err<void>('La quantité doit être au moins 1.');
      }
      if (line.unitPrice < 0 || line.days < 0) {
        return const Err<void>(
            'Le prix et le nombre de jours doivent être positifs.');
      }
      if (line.materialId != null && !materialIds.contains(line.materialId)) {
        return const Err<void>(
          'Un matériel de la liste n\'existe plus. Retirez la ligne puis réessayez.',
        );
      }
    }

    if (draft.isInvoice) {
      final Result<void> stockCheck = _stock.validateInvoice(
        draft,
        materials: _allMaterials,
        documents: _allDocuments,
        excludingDocumentId: excludingDocumentId,
      );
      if (stockCheck is Err<void>) return stockCheck;
    }

    return const Ok<void>(null);
  }

  Future<Result<RentalDocument>> create(
    RentalDocument draft, {
    required String userName,
  }) async {
    final DateTime now = DateTime.now();
    final RentalDocument document = draft.copy();

    if (document.id.trim().isEmpty) document.id = _uuid.v4();
    document.createdAt = now;
    document.createdBy = userName;
    document.status = DocumentStatus.open;
    document.closedAt = null;
    document.isDeleted = false;
    document.stockToVerify = false;
    document.payments = <Payment>[];
    if (document.type.isQuote) {
      document.validUntil ??= AppDate.addDays(
        now,
        AppConstants.quoteValidityDays,
      );
    } else {
      document.validUntil = null;
    }
    for (final DocumentLine line in document.lines) {
      if (line.id.trim().isEmpty) line.id = _uuid.v4();
      line.returns = <LineReturn>[];
    }

    final Result<void> validation = validateDraft(document);
    if (validation is Err<void>) {
      return Err<RentalDocument>(validation.message);
    }

    if (document.number.trim().isEmpty) {
      final Result<String> number = await _numbers.next(document.type);
      if (number is Err<String>) {
        return Err<RentalDocument>(number.message);
      }
      document.number = number.valueOrNull!;
    }

    await _documents.save(document);
    await _recordInitialMovements(document, userName);
    await _audit.log(
      documentId: document.id,
      userName: userName,
      field: 'Création',
      newValue: '${document.type.label} ${document.number} '
          '${document.type.isInvoice ? 'créée' : 'créé'} par $userName',
    );

    return Ok<RentalDocument>(document);
  }

  Future<Result<RentalDocument>> update(
    RentalDocument original,
    RentalDocument edited, {
    required String userName,
  }) async {
    final RentalDocument current = _fresh(original);

    if (current.isDeleted) {
      return const Err<RentalDocument>('Ce document a été supprimé.');
    }
    if (!current.isOpen) {
      return const Err<RentalDocument>(
        'Ce document est fermé : il ne peut plus être modifié.',
      );
    }
    if (current.type != edited.type) {
      return const Err<RentalDocument>(
        'Le type du document ne peut pas être changé.',
      );
    }

    final RentalDocument merged = edited.copy();
    merged.id = current.id;
    merged.number = current.number;
    merged.type = current.type;
    merged.createdAt = current.createdAt;
    merged.createdBy = current.createdBy;
    merged.status = current.status;
    merged.closedAt = current.closedAt;
    merged.isDeleted = current.isDeleted;
    merged.stockToVerify = current.stockToVerify;
    merged.originDocumentId = current.originDocumentId;
    merged.payments = current.payments
        .map((Payment payment) => Payment(
              id: payment.id,
              amount: payment.amount,
              date: payment.date,
              userName: payment.userName,
            ))
        .toList();
    merged.validUntil =
        current.type.isQuote ? (edited.validUntil ?? current.validUntil) : null;

    final Map<String, DocumentLine> oldLines = <String, DocumentLine>{
      for (final DocumentLine line in current.lines) line.id: line,
    };

    for (final DocumentLine line in merged.lines) {
      if (line.id.trim().isEmpty) line.id = _uuid.v4();
      final DocumentLine? oldLine = oldLines[line.id];
      line.returns = oldLine == null
          ? <LineReturn>[]
          : oldLine.returns
              .map((LineReturn item) => LineReturn(
                    id: item.id,
                    quantity: item.quantity,
                    date: item.date,
                    userName: item.userName,
                  ))
              .toList();

      if (oldLine != null) {
        if (line.quantity < line.returnedQuantity) {
          return Err<RentalDocument>(
            'La quantité de « ${line.designation} » ne peut pas être inférieure '
            'à la quantité déjà rendue (${line.returnedQuantity}).',
          );
        }
        if (line.materialId != oldLine.materialId &&
            line.returnedQuantity > 0) {
          return Err<RentalDocument>(
            'La ligne « ${oldLine.designation} » a des retours : son matériel '
            'ne peut plus être changé.',
          );
        }
        if (line.sold && line.returnedQuantity > 0) {
          return Err<RentalDocument>(
            'La ligne « ${line.designation} » a des retours : elle ne peut pas '
            'être marquée vendue.',
          );
        }
      }
    }

    final Set<String> newLineIds =
        merged.lines.map((DocumentLine line) => line.id).toSet();
    for (final DocumentLine oldLine in current.lines) {
      if (!newLineIds.contains(oldLine.id) && oldLine.returnedQuantity > 0) {
        return Err<RentalDocument>(
          'La ligne « ${oldLine.designation} » a des retours : elle ne peut pas '
          'être supprimée.',
        );
      }
    }

    final Result<void> validation =
        validateDraft(merged, excludingDocumentId: current.id);
    if (validation is Err<void>) return Err<RentalDocument>(validation.message);

    if (merged.isInvoice && merged.payableAmount < merged.paidAmount) {
      return Err<RentalDocument>(
        'Le montant à payer (${formatFcfa(merged.payableAmount)}) ne peut pas '
        'être inférieur au total déjà payé (${formatFcfa(merged.paidAmount)}).',
      );
    }

    await _documents.save(merged);
    await _audit.logDiff(current, merged, userName: userName);
    await _recordEditMovements(current, merged, userName);

    return Ok<RentalDocument>(merged);
  }

  Future<Result<Payment>> addPayment(
    RentalDocument document, {
    required int amount,
    required DateTime date,
    required String userName,
  }) async {
    final RentalDocument current = _fresh(document);

    if (current.isDeleted) {
      return const Err<Payment>('Ce document a été supprimé.');
    }
    if (!current.isInvoice) {
      return const Err<Payment>('Un devis ne reçoit pas de paiement.');
    }
    if (!current.isOpen) {
      return const Err<Payment>('Cette facture est fermée.');
    }
    if (amount <= 0) {
      return const Err<Payment>('Saisissez un montant supérieur à zéro.');
    }
    if (AppDate.day(date).isAfter(AppDate.today())) {
      return const Err<Payment>(
        'La date du paiement ne peut pas être dans le futur.',
      );
    }
    if (current.balanceDue <= 0) {
      return const Err<Payment>('Cette facture est déjà entièrement payée.');
    }
    if (amount > current.balanceDue) {
      return Err<Payment>(
        'Le montant dépasse le reste à payer '
        '(${formatFcfa(current.balanceDue)}).',
      );
    }

    final Payment payment = Payment(
      id: _uuid.v4(),
      amount: amount,
      date: date,
      userName: userName,
    );
    final RentalDocument updated = current.copy()..payments.add(payment);
    await _documents.save(updated);
    await _audit.log(
      documentId: updated.id,
      userName: userName,
      field: 'Paiement',
      newValue: '${formatFcfa(amount)} le ${AppDate.format(date)}',
    );
    return Ok<Payment>(payment);
  }

  Future<Result<void>> addReturn(
    RentalDocument document, {
    required String lineId,
    required int quantity,
    required DateTime date,
    required String userName,
  }) async {
    final RentalDocument current = _fresh(document);

    if (current.isDeleted) {
      return const Err<void>('Ce document a été supprimé.');
    }
    if (!current.isInvoice) {
      return const Err<void>('Un devis ne reçoit pas de retour.');
    }
    if (!current.isOpen) {
      return const Err<void>('Cette facture est fermée.');
    }
    if (quantity <= 0) {
      return const Err<void>('Saisissez une quantité supérieure à zéro.');
    }
    if (AppDate.day(date).isAfter(AppDate.today())) {
      return const Err<void>(
        'La date du retour ne peut pas être dans le futur.',
      );
    }

    final RentalDocument updated = current.copy();
    final int index =
        updated.lines.indexWhere((DocumentLine line) => line.id == lineId);
    if (index < 0) {
      return const Err<void>('Cette ligne n\'existe plus.');
    }
    final DocumentLine line = updated.lines[index];
    if (line.sold) {
      return const Err<void>(
          'Cette ligne a été vendue : aucun retour attendu.');
    }
    if (quantity > line.remainingQuantity) {
      return Err<void>(
        'Il ne reste que ${line.remainingQuantity} '
        '${line.designation.toLowerCase()} à rendre.',
      );
    }

    line.returns.add(
      LineReturn(
        id: _uuid.v4(),
        quantity: quantity,
        date: date,
        userName: userName,
      ),
    );
    await _documents.save(updated);
    await _audit.log(
      documentId: updated.id,
      userName: userName,
      field: 'Retour',
      newValue: '$quantity ${line.designation} le ${AppDate.format(date)}',
    );
    await _movements.add(
      StockMovement(
        id: _uuid.v4(),
        materialId: line.materialId ?? '',
        type: StockMovementType.returned,
        quantity: quantity,
        documentId: updated.id,
        documentNumber: updated.number,
        date: date,
        userName: userName,
      ),
    );
    return const Ok<void>(null);
  }

  Future<Result<void>> close(
    RentalDocument document, {
    required String userName,
  }) async {
    final RentalDocument current = _fresh(document);

    if (!current.isInvoice) {
      return const Err<void>('Un devis ne se ferme pas.');
    }
    if (!current.isOpen) {
      return const Err<void>('Cette facture est déjà fermée.');
    }
    if (current.hasUnreturned) {
      return Err<void>(
        'Fermeture impossible : ${current.unreturnedPieces} pièce(s) '
        'ne sont pas encore rendues.',
      );
    }
    if (current.balanceDue > 0) {
      return Err<void>(
        'Fermeture impossible : ${formatFcfa(current.balanceDue)} restent à payer.',
      );
    }

    final RentalDocument updated = current.copy()
      ..status = DocumentStatus.closed
      ..closedAt = DateTime.now();
    await _documents.save(updated);
    await _audit.log(
      documentId: updated.id,
      userName: userName,
      field: 'Fermeture',
      newValue: 'Fermée le ${AppDate.format(updated.closedAt!)}',
    );
    return const Ok<void>(null);
  }

  Future<Result<RentalDocument>> convertQuoteToInvoice(
    RentalDocument quote, {
    required String userName,
  }) async {
    final RentalDocument current = _fresh(quote);

    if (!current.isQuote) {
      return const Err<RentalDocument>('Ce document est déjà une facture.');
    }
    if (current.isDeleted) {
      return const Err<RentalDocument>('Ce devis a été supprimé.');
    }

    final RentalDocument? existing = invoiceFromQuote(current.id);
    if (existing != null) {
      return Err<RentalDocument>(
        'Ce devis a déjà été transformé en facture (${existing.number}).',
      );
    }

    final RentalDocument draftInvoice = current.duplicateAs(
      type: DocumentType.invoice,
      number: '',
      createdBy: userName,
      newId: () => _uuid.v4(),
      now: DateTime.now(),
    );

    final Result<void> validation = validateDraft(draftInvoice);
    if (validation is Err<void>) return Err<RentalDocument>(validation.message);

    final Result<String> invoiceNumber =
        await _numbers.next(DocumentType.invoice);
    if (invoiceNumber is Err<String>) {
      return Err<RentalDocument>(invoiceNumber.message);
    }
    draftInvoice.number = invoiceNumber.valueOrNull!;

    await _documents.save(draftInvoice);
    await _recordInitialMovements(draftInvoice, userName);
    await _audit.log(
      documentId: draftInvoice.id,
      userName: userName,
      field: 'Création',
      newValue:
          'Facture ${draftInvoice.number} créée depuis le devis ${current.number}',
    );
    await _audit.log(
      documentId: current.id,
      userName: userName,
      field: 'Transformation',
      newValue: 'Devis transformé en facture ${draftInvoice.number}',
    );

    return Ok<RentalDocument>(draftInvoice);
  }

  Future<Result<RentalDocument>> convertInvoiceToQuote(
    RentalDocument invoice, {
    required String userName,
  }) async {
    final RentalDocument current = _fresh(invoice);

    if (!current.isInvoice) {
      return const Err<RentalDocument>('Ce document est déjà un devis.');
    }
    if (current.isDeleted) {
      return const Err<RentalDocument>('Cette facture a été supprimée.');
    }

    final RentalDocument draftQuote = current.duplicateAs(
      type: DocumentType.quote,
      number: '',
      createdBy: userName,
      newId: () => _uuid.v4(),
      now: DateTime.now(),
    );

    final Result<void> validation = validateDraft(draftQuote);
    if (validation is Err<void>) return Err<RentalDocument>(validation.message);

    final Result<String> quoteNumber =
        await _numbers.next(DocumentType.quote);
    if (quoteNumber is Err<String>) {
      return Err<RentalDocument>(quoteNumber.message);
    }
    draftQuote.number = quoteNumber.valueOrNull!;

    await _documents.save(draftQuote);
    await _audit.log(
      documentId: draftQuote.id,
      userName: userName,
      field: 'Création',
      newValue:
          'Devis ${draftQuote.number} créé depuis la facture ${current.number}',
    );
    return Ok<RentalDocument>(draftQuote);
  }

  Future<Result<void>> softDelete(
    RentalDocument document, {
    required UserRole role,
    required String userName,
  }) async {
    if (!role.isOwner) {
      return const Err<void>(
        'Seul le propriétaire peut supprimer une facture.',
      );
    }

    final RentalDocument current = _fresh(document);
    if (!current.isInvoice) {
      return const Err<void>('Seule une facture peut être supprimée.');
    }
    if (!current.isClosed) {
      return const Err<void>(
        'Seules les factures fermées peuvent être supprimées.',
      );
    }
    if (current.isDeleted) {
      return const Ok<void>(null);
    }

    final RentalDocument updated = current.copy()..isDeleted = true;
    await _documents.save(updated);
    await _audit.log(
      documentId: updated.id,
      userName: userName,
      field: 'Suppression',
      newValue: 'Suppression douce le ${AppDate.format(DateTime.now())} '
          '(bilans conservés)',
    );
    return const Ok<void>(null);
  }

  /// Facture issue d'un devis, s'il a déjà été transformé.
  RentalDocument? invoiceFromQuote(String quoteId) {
    for (final RentalDocument document in _allDocuments) {
      if (document.isInvoice && document.originDocumentId == quoteId) {
        return document;
      }
    }
    return null;
  }

  Future<void> _recordInitialMovements(
    RentalDocument document,
    String userName,
  ) async {
    if (!document.isInvoice) return;
    final DateTime now = DateTime.now();
    final List<StockMovement> movements = <StockMovement>[];
    for (final DocumentLine line in document.lines) {
      final String? materialId = line.materialId;
      if (materialId == null) continue;
      movements.add(
        StockMovement(
          id: _uuid.v4(),
          materialId: materialId,
          type: line.sold ? StockMovementType.sale : StockMovementType.out,
          quantity: line.quantity,
          documentId: document.id,
          documentNumber: document.number,
          date: now,
          userName: userName,
        ),
      );
    }
    await _movements.addAll(movements);
  }

  Future<void> _recordEditMovements(
    RentalDocument before,
    RentalDocument after,
    String userName,
  ) async {
    if (!after.isInvoice) return;

    final Map<String, int> oldEngaged = _engagedByMaterial(before);
    final Map<String, int> newEngaged = _engagedByMaterial(after);
    final Set<String> materialIds = <String>{
      ...oldEngaged.keys,
      ...newEngaged.keys,
    };

    final DateTime now = DateTime.now();
    final List<StockMovement> movements = <StockMovement>[];
    for (final String materialId in materialIds) {
      final int delta =
          (newEngaged[materialId] ?? 0) - (oldEngaged[materialId] ?? 0);
      if (delta == 0) continue;
      movements.add(
        StockMovement(
          id: _uuid.v4(),
          materialId: materialId,
          type: StockMovementType.adjustment,
          quantity: delta,
          documentId: after.id,
          documentNumber: after.number,
          date: now,
          userName: userName,
        ),
      );
    }
    await _movements.addAll(movements);
  }

  Map<String, int> _engagedByMaterial(RentalDocument document) {
    final Map<String, int> result = <String, int>{};
    if (document.isQuote) return result;
    for (final DocumentLine line in document.lines) {
      final String? materialId = line.materialId;
      if (materialId == null) continue;
      final int quantity = line.sold ? line.quantity : line.remainingQuantity;
      result[materialId] = (result[materialId] ?? 0) + quantity;
    }
    return result;
  }
}
