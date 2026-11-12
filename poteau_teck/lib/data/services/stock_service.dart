import 'dart:math' as math;

import '../../core/utils/result.dart';
import '../models/models.dart';

/// Niveau de stock d'un matériel.
class StockLevel {
  const StockLevel({
    required this.materialId,
    required this.total,
    required this.sold,
    required this.rented,
  });

  final String materialId;
  final int total;
  final int sold;
  final int rented;

  int get available => math.max(0, total - sold - rented);

  int get engaged => sold + rented;

  double get ratio => total <= 0 ? 0 : (available / total).clamp(0, 1);

  bool get isOut => available <= 0;

  bool get isLow => available > 0 && ratio <= 0.25;
}

/// Calcule la disponibilité à partir des documents, jamais d'un compteur
/// séparé : les données restent cohérentes après modification ou suppression.
class StockService {
  const StockService();

  /// Disponibilité de chaque matériel.
  ///
  /// Les devis sont ignorés. Les documents supprimés en douceur restent
  /// comptés (les bilans ne changent pas et une vente reste une vente).
  Map<String, StockLevel> levels({
    required List<RentalMaterial> materials,
    required List<RentalDocument> documents,
  }) {
    final Map<String, List<int>> engaged = <String, List<int>>{};
    for (final RentalDocument document in documents) {
      if (document.isQuote) continue;
      for (final DocumentLine line in document.lines) {
        final String? materialId = line.materialId;
        if (materialId == null) continue;
        final List<int> counts =
            engaged.putIfAbsent(materialId, () => <int>[0, 0]);
        if (line.sold) {
          counts[0] += line.quantity;
        } else {
          counts[1] += line.remainingQuantity;
        }
      }
    }

    return <String, StockLevel>{
      for (final RentalMaterial material in materials)
        material.id: StockLevel(
          materialId: material.id,
          total: material.totalQuantity,
          sold: engaged[material.id]?[0] ?? 0,
          rented: engaged[material.id]?[1] ?? 0,
        ),
    };
  }

  int availableFor(
    String materialId, {
    required List<RentalMaterial> materials,
    required List<RentalDocument> documents,
    String? excludingDocumentId,
  }) {
    final RentalMaterial? material = _findMaterial(materials, materialId);
    if (material == null) return 0;

    int sold = 0;
    int rented = 0;
    for (final RentalDocument document in documents) {
      if (document.isQuote || document.id == excludingDocumentId) continue;
      for (final DocumentLine line in document.lines) {
        if (line.materialId != materialId) continue;
        if (line.sold) {
          sold += line.quantity;
        } else {
          rented += line.remainingQuantity;
        }
      }
    }
    return math.max(0, material.totalQuantity - sold - rented);
  }

  /// Vérifie une facture (jamais un devis) avant enregistrement.
  Result<void> validateInvoice(
    RentalDocument draft, {
    required List<RentalMaterial> materials,
    required List<RentalDocument> documents,
    String? excludingDocumentId,
  }) {
    if (draft.isQuote) return const Ok<void>(null);

    final Map<String, int> requestedSold = <String, int>{};
    final Map<String, int> requestedRented = <String, int>{};

    for (final DocumentLine line in draft.lines) {
      final String? materialId = line.materialId;
      if (materialId == null) continue;
      if (line.sold) {
        requestedSold[materialId] =
            (requestedSold[materialId] ?? 0) + line.quantity;
      } else {
        requestedRented[materialId] =
            (requestedRented[materialId] ?? 0) + line.remainingQuantity;
      }
    }

    for (final String materialId in <String>{
      ...requestedSold.keys,
      ...requestedRented.keys,
    }) {
      final RentalMaterial? material = _findMaterial(materials, materialId);
      if (material == null) {
        return const Err<void>(
          'Un matériel de la liste n\'existe plus. Retirez la ligne puis réessayez.',
        );
      }

      int soldByOthers = 0;
      int rentedByOthers = 0;
      for (final RentalDocument document in documents) {
        if (document.isQuote || document.id == excludingDocumentId) continue;
        for (final DocumentLine line in document.lines) {
          if (line.materialId != materialId) continue;
          if (line.sold) {
            soldByOthers += line.quantity;
          } else {
            rentedByOthers += line.remainingQuantity;
          }
        }
      }

      final int available = math.max(
        0,
        material.totalQuantity - soldByOthers - rentedByOthers,
      );
      final int requested =
          (requestedSold[materialId] ?? 0) + (requestedRented[materialId] ?? 0);

      if (requested > available) {
        final String name = _lowerFirst(material.name);
        return Err<void>(
          'Il ne reste que $available $name '
          '${available > 1 ? 'disponibles' : 'disponible'} '
          '(demandé : $requested).',
        );
      }
    }

    return const Ok<void>(null);
  }

  RentalMaterial? _findMaterial(List<RentalMaterial> materials, String id) {
    for (final RentalMaterial material in materials) {
      if (material.id == id) return material;
    }
    return null;
  }

  String _lowerFirst(String value) {
    if (value.isEmpty) return value;
    return value[0].toLowerCase() + value.substring(1);
  }
}
