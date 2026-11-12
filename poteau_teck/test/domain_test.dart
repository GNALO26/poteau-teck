import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:poteau_teck/core/utils/currency.dart';
import 'package:poteau_teck/core/utils/date_utils.dart';
import 'package:poteau_teck/data/models/document_line.dart';
import 'package:poteau_teck/data/models/enums.dart';
import 'package:poteau_teck/data/models/material.dart';
import 'package:poteau_teck/data/models/payment.dart';
import 'package:poteau_teck/data/models/rental_document.dart';
import 'package:poteau_teck/data/services/stock_service.dart';
import 'package:poteau_teck/features/bilans/bilan_calculator.dart';

DocumentLine line({
  String id = 'line-1',
  String? materialId = 'mat-1',
  String designation = 'Chandelle 3,20 m',
  int quantity = 1,
  PriceMode mode = PriceMode.day,
  int unitPrice = 0,
  int days = 0,
  bool sold = false,
  List<LineReturn>? returns,
}) {
  return DocumentLine(
    id: id,
    materialId: materialId,
    designation: designation,
    quantity: quantity,
    priceMode: mode,
    unitPrice: unitPrice,
    days: days,
    sold: sold,
    returns: returns ?? <LineReturn>[],
  );
}

DocumentLine withReturns(DocumentLine source, int quantity) {
  return source.copyWith(
    returns: <LineReturn>[LineReturn(id: 'r-1', quantity: quantity)],
  );
}

RentalDocument invoice({
  String id = 'doc-1',
  String number = 'FAC-0001',
  List<DocumentLine>? lines,
  List<Payment>? payments,
  int discount = 0,
  int deposit = 0,
  bool deleted = false,
  DocumentStatus status = DocumentStatus.open,
  DateTime? departure,
  DateTime? plannedReturn,
  DateTime? slab,
}) {
  return RentalDocument(
    id: id,
    type: DocumentType.invoice,
    number: number,
    clientName: 'Koffi Adjovi',
    departureDate: departure ?? DateTime(2026, 10, 1),
    plannedReturnDate: plannedReturn ?? DateTime(2026, 10, 25),
    slabDate: slab,
    discount: discount,
    deposit: deposit,
    status: status,
    isDeleted: deleted,
    lines: lines ?? <DocumentLine>[],
    payments: payments ?? <Payment>[],
  );
}

RentalMaterial material({int total = 100}) {
  return RentalMaterial(
    id: 'mat-1',
    name: 'Chandelle 3,20 m',
    totalQuantity: total,
  );
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('fr_FR', null);
  });

  group('Montants d’une ligne', () {
    test('mode jour : quantité × prix × jours', () {
      expect(
        line(quantity: 2, mode: PriceMode.day, unitPrice: 5000, days: 4).amount,
        40000,
      );
    });

    test('mode unitaire : quantité × prix', () {
      expect(
        line(quantity: 100, mode: PriceMode.unit, unitPrice: 800).amount,
        80000,
      );
    });

    test('mode fixe : le prix compte une fois, la quantité reste sur le stock',
        () {
      final DocumentLine fixed = line(
        quantity: 30,
        mode: PriceMode.fixed,
        unitPrice: 10000,
      );
      expect(fixed.amount, 10000);
      expect(fixed.quantity, 30);
    });
  });

  group('Retours et totaux', () {
    test('quantité restante après retours', () {
      final DocumentLine item = withReturns(
        line(quantity: 10),
        3,
      );
      expect(item.returnedQuantity, 3);
      expect(item.remainingQuantity, 7);
      expect(item.isFullyReturned, isFalse);
    });

    test('ligne vendue : aucun retour attendu', () {
      final DocumentLine sold = line(quantity: 10, sold: true);
      expect(sold.remainingQuantity, 0);
      expect(sold.isFullyReturned, isTrue);
    });

    test('prestation libre : aucun retour attendu', () {
      final DocumentLine prestation = line(
        materialId: null,
        quantity: 3,
        mode: PriceMode.fixed,
        unitPrice: 25000,
      );
      expect(prestation.remainingQuantity, 0);
      expect(prestation.isFullyReturned, isTrue);
    });

    test('montant, remise, paiements et reste', () {
      final RentalDocument doc = invoice(
        lines: <DocumentLine>[
          line(quantity: 60, unitPrice: 150, days: 21),
        ],
        discount: 5000,
        payments: <Payment>[
          Payment(amount: 100000, date: DateTime(2026, 10, 1)),
          Payment(amount: 20000, date: DateTime(2026, 10, 3)),
        ],
      );
      expect(doc.totalAmount, 189000);
      expect(doc.payableAmount, 184000);
      expect(doc.paidAmount, 120000);
      expect(doc.balanceDue, 64000);
      expect(doc.deposit, 0);
    });

    test('le devis n’a ni paiement ni effet sur le stock', () {
      final RentalDocument quote = RentalDocument(
        type: DocumentType.quote,
        number: 'DEV-0001',
        clientName: 'Client',
        departureDate: DateTime(2026, 10, 1),
        plannedReturnDate: DateTime(2026, 10, 10),
        lines: <DocumentLine>[line(quantity: 50)],
      );
      expect(quote.isQuote, isTrue);
      expect(quote.payments, isEmpty);
    });
  });

  group('Dates et alertes', () {
    test('durée du contrat', () {
      final RentalDocument doc = invoice();
      expect(doc.durationDays, 24);
    });

    test('21e jour = dalle + 21 jours', () {
      final RentalDocument doc = invoice(slab: DateTime(2026, 10, 5));
      expect(doc.twentyFirstDay, DateTime(2026, 10, 26));
      expect(AppDate.format(doc.twentyFirstDay), '26/10/2026');
    });

    test('retard seulement si ouverte, dépassée et non rendue', () {
      final RentalDocument late = invoice(
        lines: <DocumentLine>[line(quantity: 10)],
      );
      expect(late.isLate(DateTime(2026, 10, 29)), isTrue);
      expect(late.isLate(DateTime(2026, 10, 25)), isFalse);

      final RentalDocument returned = invoice(
        lines: <DocumentLine>[withReturns(line(quantity: 10), 10)],
      );
      expect(returned.isLate(DateTime(2026, 10, 29)), isFalse);

      final RentalDocument closed = invoice(
        status: DocumentStatus.closed,
        lines: <DocumentLine>[line(quantity: 10)],
      );
      expect(closed.isLate(DateTime(2026, 10, 29)), isFalse);

      final RentalDocument quote = RentalDocument(
        type: DocumentType.quote,
        departureDate: DateTime(2026, 10, 1),
        plannedReturnDate: DateTime(2026, 10, 2),
        lines: <DocumentLine>[line(quantity: 10)],
      );
      expect(quote.isLate(DateTime(2026, 10, 29)), isFalse);
    });

    test('alerte du 21e jour si dalle + 21 atteinte et matériel non rendu', () {
      final RentalDocument doc = invoice(
        slab: DateTime(2026, 10, 5),
        lines: <DocumentLine>[line(quantity: 10)],
      );
      expect(doc.isTwentyFirstDayReached(DateTime(2026, 10, 25)), isFalse);
      expect(doc.isTwentyFirstDayReached(DateTime(2026, 10, 26)), isTrue);
    });

    test('fermeture possible seulement si tout est rendu et payé', () {
      final DocumentLine paidLine =
          line(quantity: 10, unitPrice: 1000, days: 1);
      final RentalDocument doc = invoice(
        lines: <DocumentLine>[withReturns(paidLine, 10)],
        payments: <Payment>[Payment(amount: 10000)],
      );
      expect(doc.canClose, isTrue);
      final RentalDocument unpaid = invoice(
        lines: <DocumentLine>[withReturns(paidLine, 10)],
      );
      expect(unpaid.canClose, isFalse);

      final DocumentLine prestation = line(
        materialId: null,
        quantity: 1,
        mode: PriceMode.fixed,
        unitPrice: 30000,
      );
      final RentalDocument service = invoice(
        lines: <DocumentLine>[prestation],
        payments: <Payment>[Payment(amount: 30000)],
      );
      expect(service.canClose, isTrue);
    });
  });

  group('Stock', () {
    const StockService service = StockService();

    test('disponible = total − vendu − loué', () {
      final RentalDocument doc = invoice(
        lines: <DocumentLine>[
          line(quantity: 30, unitPrice: 100, days: 1),
        ],
      );
      final Map<String, StockLevel> levels = service.levels(
        materials: <RentalMaterial>[material()],
        documents: <RentalDocument>[doc],
      );
      expect(levels['mat-1']!.rented, 30);
      expect(levels['mat-1']!.available, 70);
    });

    test('les retours libèrent le stock, les ventes le consomment', () {
      final RentalDocument doc = invoice(
        lines: <DocumentLine>[
          withReturns(line(quantity: 30), 10),
          line(
            id: 'line-2',
            quantity: 5,
            sold: true,
          ),
        ],
      );
      final Map<String, StockLevel> levels = service.levels(
        materials: <RentalMaterial>[material()],
        documents: <RentalDocument>[doc],
      );
      expect(levels['mat-1']!.rented, 20);
      expect(levels['mat-1']!.sold, 5);
      expect(levels['mat-1']!.available, 75);
    });

    test('un devis ne réserve jamais de stock', () {
      final RentalDocument quote = RentalDocument(
        type: DocumentType.quote,
        lines: <DocumentLine>[line(quantity: 100)],
      );
      final Map<String, StockLevel> levels = service.levels(
        materials: <RentalMaterial>[material()],
        documents: <RentalDocument>[quote],
      );
      expect(levels['mat-1']!.available, 100);
    });

    test('stock insuffisant bloqué avec message clair', () {
      final RentalDocument draft = invoice(
        lines: <DocumentLine>[line(quantity: 120)],
      );
      final result = service.validateInvoice(
        draft,
        materials: <RentalMaterial>[material()],
        documents: <RentalDocument>[],
      );
      expect(result.isFailure, isTrue);
      expect(result.errorOrNull, contains('Il ne reste que 100'));
    });

    test('modification : le document en cours est exclu du calcul', () {
      final RentalDocument existing = invoice(
        lines: <DocumentLine>[line(quantity: 30)],
      );
      final RentalDocument draft = invoice(
        lines: <DocumentLine>[line(quantity: 90)],
      );
      final result = service.validateInvoice(
        draft,
        materials: <RentalMaterial>[material()],
        documents: <RentalDocument>[existing],
        excludingDocumentId: existing.id,
      );
      expect(result.isSuccess, isTrue);
    });
  });

  group('Bilans', () {
    test('facturé au départ, reçu au paiement, devis exclu, supprimé inclus',
        () {
      final RentalDocument november = invoice(
        id: 'a',
        number: 'FAC-0001',
        departure: DateTime(2026, 11, 4),
        plannedReturn: DateTime(2026, 11, 28),
        lines: <DocumentLine>[
          line(quantity: 10, unitPrice: 9000, days: 1),
        ],
        payments: <Payment>[
          Payment(amount: 50000, date: DateTime(2026, 11, 4)),
          Payment(amount: 40000, date: DateTime(2026, 11, 5)),
        ],
      );
      final RentalDocument october = invoice(
        id: 'b',
        number: 'FAC-0000',
        departure: DateTime(2026, 10, 1),
        plannedReturn: DateTime(2026, 10, 20),
        lines: <DocumentLine>[line(quantity: 1, unitPrice: 176000, days: 1)],
        payments: <Payment>[
          Payment(amount: 10000, date: DateTime(2026, 11, 4)),
        ],
      );
      final RentalDocument deleted = invoice(
        id: 'c',
        number: 'FAC-0002',
        departure: DateTime(2026, 11, 10),
        plannedReturn: DateTime(2026, 11, 20),
        lines: <DocumentLine>[
          line(
            designation: 'Planche de 30 cm',
            quantity: 1,
            unitPrice: 20000,
            days: 1,
          ),
        ],
        deleted: true,
      );
      final RentalDocument quote = RentalDocument(
        id: 'd',
        type: DocumentType.quote,
        departureDate: DateTime(2026, 11, 4),
        plannedReturnDate: DateTime(2026, 11, 10),
        lines: <DocumentLine>[line(quantity: 1, unitPrice: 30000)],
      );

      final BilanData bilans = computeBilan(
        documents: <RentalDocument>[november, october, deleted, quote],
        range: BilanRange(
          start: DateTime(2026, 11, 1),
          end: DateTime(2026, 11, 30),
          label: 'Novembre 2026',
        ),
      );

      expect(bilans.invoices.length, 2); // la facture supprimée reste incluse
      expect(bilans.billed, 90000 + 20000);
      expect(bilans.received, 50000 + 40000 + 10000);
      expect(bilans.outstanding, 20000);
      expect(bilans.payments.length, 3);
      expect(bilans.byMaterial.first.amount, 90000);
    });
  });

  group('Montants FCFA', () {
    test('formatage entier sans décimale', () {
      expect(formatFcfa(279000), '279 000 FCFA');
      expect(formatFcfa(0), '0 FCFA');
      expect(formatNumber(1000000), '1 000 000');
    });

    test('saisie libre convertie en entier', () {
      expect(parseAmount('50 000 F'), 50000);
      expect(parseAmount(''), 0);
    });
  });
}
