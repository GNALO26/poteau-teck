import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/rental_document.dart';
import '../data/services/stock_service.dart';
import 'documents_provider.dart';
import 'materials_provider.dart';
import 'services_provider.dart';

final Provider<Map<String, StockLevel>> stockLevelsProvider =
    Provider<Map<String, StockLevel>>((Ref ref) {
  return ref.watch(stockServiceProvider).levels(
        materials: ref.watch(allMaterialsProvider),
        documents: ref.watch(allDocumentsProvider),
      );
});

final Provider<int> totalOutstandingProvider = Provider<int>((Ref ref) {
  int total = 0;
  for (final RentalDocument document in ref.watch(openLocationsProvider)) {
    total += math.max(0, document.balanceDue);
  }
  return total;
});
