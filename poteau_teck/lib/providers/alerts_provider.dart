import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/utils/date_utils.dart';
import '../data/models/rental_document.dart';
import 'documents_provider.dart';

class AlertsData {
  const AlertsData({
    required this.late,
    required this.day21,
    required this.now,
  });

  final List<RentalDocument> late;
  final List<RentalDocument> day21;
  final DateTime now;

  int get lateCount => late.length;

  int get day21Count => day21.length;

  /// Nombre de factures distinctes en alerte (une facture peut être dans
  /// les deux listes).
  int get activeCount {
    final Set<String> ids = <String>{
      ...late.map((RentalDocument document) => document.id),
      ...day21.map((RentalDocument document) => document.id),
    };
    return ids.length;
  }

  bool get isEmpty => late.isEmpty && day21.isEmpty;
}

/// Alertes calculées sur l'appareil, à partir des seules dates.
final Provider<AlertsData> alertsProvider = Provider<AlertsData>((Ref ref) {
  final DateTime now = DateTime.now();
  final List<RentalDocument> candidates = ref
      .watch(openLocationsProvider)
      .where((RentalDocument document) => document.hasUnreturned)
      .toList();

  final List<RentalDocument> late = candidates
      .where((RentalDocument document) => document.isLate(now))
      .toList()
    ..sort(
      (RentalDocument a, RentalDocument b) =>
          a.plannedReturnDate.compareTo(b.plannedReturnDate),
    );

  final List<RentalDocument> day21 = candidates
      .where((RentalDocument document) => document.isTwentyFirstDayReached(now))
      .toList()
    ..sort(
      (RentalDocument a, RentalDocument b) =>
          a.twentyFirstDay!.compareTo(b.twentyFirstDay!),
    );

  return AlertsData(late: late, day21: day21, now: now);
});

final Provider<List<RentalDocument>> todayReturnsProvider =
    Provider<List<RentalDocument>>((Ref ref) {
  final DateTime today = AppDate.today();
  return ref
      .watch(openLocationsProvider)
      .where(
        (RentalDocument document) =>
            document.hasUnreturned &&
            AppDate.sameDay(document.plannedReturnDate, today),
      )
      .toList(growable: false);
});
