import 'dart:math' as math;

import '../../core/utils/date_utils.dart';
import '../../data/models/payment.dart';
import '../../data/models/rental_document.dart';

enum BilanPeriod { day, month, year, custom }

class BilanRange {
  const BilanRange({
    required this.start,
    required this.end,
    required this.label,
  });

  final DateTime start;
  final DateTime end;
  final String label;

  bool contains(DateTime date) => AppDate.isBetween(date, start, end);
}

class BilanMaterialLine {
  const BilanMaterialLine({required this.name, required this.amount});

  final String name;
  final int amount;
}

class BilanPaymentRow {
  const BilanPaymentRow({required this.document, required this.payment});

  final RentalDocument document;
  final Payment payment;
}

class BilanData {
  const BilanData({
    required this.range,
    required this.invoices,
    required this.payments,
    required this.billed,
    required this.received,
    required this.outstanding,
    required this.byMaterial,
  });

  final BilanRange range;
  final List<RentalDocument> invoices;
  final List<BilanPaymentRow> payments;
  final int billed;
  final int received;
  final int outstanding;
  final List<BilanMaterialLine> byMaterial;

  bool get isEmpty => invoices.isEmpty && payments.isEmpty;
}

BilanRange rangeForPeriod(
  BilanPeriod period, {
  DateTimeRangeLike? custom,
  DateTime? now,
}) {
  final DateTime today = AppDate.day(now ?? DateTime.now());
  switch (period) {
    case BilanPeriod.day:
      return BilanRange(
        start: today,
        end: today,
        label: AppDate.long(today),
      );
    case BilanPeriod.month:
      final DateTime start = AppDate.startOfMonth(today);
      final DateTime end = AppDate.endOfMonth(today);
      return BilanRange(
        start: start,
        end: end,
        label: AppDate.monthYear(start),
      );
    case BilanPeriod.year:
      return BilanRange(
        start: AppDate.startOfYear(today),
        end: AppDate.endOfYear(today),
        label: '${today.year}',
      );
    case BilanPeriod.custom:
      final DateTime start = custom?.start ?? AppDate.startOfMonth(today);
      final DateTime end = custom?.end ?? today;
      return BilanRange(
        start: AppDate.day(start),
        end: AppDate.day(end),
        label: 'Du ${AppDate.format(start)} au ${AppDate.format(end)}',
      );
  }
}

/// Calcule le bilan à partir de tous les documents (y compris supprimés
/// en douceur : les bilans ne changent pas après suppression).
BilanData computeBilan({
  required List<RentalDocument> documents,
  required BilanRange range,
}) {
  final List<RentalDocument> invoices = documents
      .where(
        (RentalDocument document) =>
            document.isInvoice && range.contains(document.departureDate),
      )
      .toList()
    ..sort(
      (RentalDocument a, RentalDocument b) =>
          a.departureDate.compareTo(b.departureDate),
    );

  final List<RentalDocument> allInvoices =
      documents.where((RentalDocument document) => document.isInvoice).toList();

  final List<BilanPaymentRow> payments = <BilanPaymentRow>[];
  for (final RentalDocument document in allInvoices) {
    for (final Payment payment in document.payments) {
      if (range.contains(payment.date)) {
        payments.add(BilanPaymentRow(document: document, payment: payment));
      }
    }
  }
  payments.sort(
    (BilanPaymentRow a, BilanPaymentRow b) =>
        b.payment.date.compareTo(a.payment.date),
  );

  int billed = 0;
  int outstanding = 0;
  final Map<String, int> byMaterial = <String, int>{};

  for (final RentalDocument document in invoices) {
    billed += document.payableAmount;
    outstanding += math.max(0, document.balanceDue);
    for (final line in document.lines) {
      final String name = line.designation.trim().isEmpty
          ? 'Sans désignation'
          : line.designation.trim();
      byMaterial[name] = (byMaterial[name] ?? 0) + line.amount;
    }
  }

  final List<BilanMaterialLine> materialLines = byMaterial.entries
      .map(
        (MapEntry<String, int> entry) =>
            BilanMaterialLine(name: entry.key, amount: entry.value),
      )
      .toList()
    ..sort((BilanMaterialLine a, BilanMaterialLine b) =>
        b.amount.compareTo(a.amount));

  return BilanData(
    range: range,
    invoices: invoices,
    payments: payments,
    billed: billed,
    received: payments.fold<int>(
      0,
      (int sum, BilanPaymentRow row) => sum + row.payment.amount,
    ),
    outstanding: outstanding,
    byMaterial: materialLines,
  );
}

/// Petit type compatible avec DateTimeRange, sans dépendre de Flutter.
class DateTimeRangeLike {
  const DateTimeRangeLike({required this.start, required this.end});

  final DateTime start;
  final DateTime end;
}
