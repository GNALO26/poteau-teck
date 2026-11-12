import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/material.dart';
import 'storage_providers.dart';

final StreamProvider<List<RentalMaterial>> materialsAsyncProvider =
    StreamProvider<List<RentalMaterial>>(
  (Ref ref) => ref.watch(materialRepositoryProvider).watchAll(),
);

final StreamProvider<List<RentalMaterial>> allMaterialsAsyncProvider =
    StreamProvider<List<RentalMaterial>>(
  (Ref ref) =>
      ref.watch(materialRepositoryProvider).watchAll(includeInactive: true),
);

final Provider<List<RentalMaterial>> materialsProvider =
    Provider<List<RentalMaterial>>(
  (Ref ref) =>
      ref.watch(materialsAsyncProvider).valueOrNull ?? const <RentalMaterial>[],
);

final Provider<List<RentalMaterial>> allMaterialsProvider =
    Provider<List<RentalMaterial>>(
  (Ref ref) =>
      ref.watch(allMaterialsAsyncProvider).valueOrNull ??
      const <RentalMaterial>[],
);

final Provider<List<RentalMaterial>> archivedMaterialsProvider =
    Provider<List<RentalMaterial>>((Ref ref) {
  final Set<String> activeIds = ref
      .watch(materialsProvider)
      .map((RentalMaterial material) => material.id)
      .toSet();
  return ref
      .watch(allMaterialsProvider)
      .where((RentalMaterial material) => !activeIds.contains(material.id))
      .toList(growable: false);
});
