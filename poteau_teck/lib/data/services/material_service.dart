import 'package:uuid/uuid.dart';

import '../../core/utils/result.dart';
import '../models/models.dart';
import '../repositories/material_repository.dart';

/// Création, modification et retrait des matériels.
class MaterialService {
  MaterialService(this._repository);

  final MaterialRepository _repository;
  final Uuid _uuid = const Uuid();

  Future<Result<RentalMaterial>> save(
    RentalMaterial draft, {
    required bool isNew,
    required List<RentalDocument> documents,
  }) async {
    final String name = draft.name.trim();
    if (name.isEmpty) {
      return const Err<RentalMaterial>('Indiquez le nom du matériel.');
    }
    if (draft.totalQuantity < 0) {
      return const Err<RentalMaterial>(
        'La quantité totale ne peut pas être négative.',
      );
    }

    int engaged = 0;
    for (final RentalDocument document in documents) {
      if (document.isQuote) continue;
      for (final DocumentLine line in document.lines) {
        if (line.materialId != draft.id) continue;
        engaged += line.sold ? line.quantity : line.remainingQuantity;
      }
    }

    if (!isNew && draft.totalQuantity < engaged) {
      return Err<RentalMaterial>(
        'Ce matériel a $engaged pièce(s) sorties ou vendues. '
        'Le total ne peut pas être inférieur à $engaged.',
      );
    }

    if (isNew || draft.id.trim().isEmpty) {
      draft.id = _uuid.v4();
      draft.createdAt = DateTime.now();
    }
    draft.name = name;
    final String? detail = draft.detail?.trim();
    draft.detail = detail == null || detail.isEmpty ? null : detail;

    await _repository.save(draft);
    return Ok<RentalMaterial>(draft);
  }

  Future<void> setActive(RentalMaterial material, bool active) async {
    material.isActive = active;
    await _repository.save(material);
  }
}
