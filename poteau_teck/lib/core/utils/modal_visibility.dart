import 'package:flutter/foundation.dart';

/// Compteur global de modales (feuilles et boîtes de dialogue).
/// Permet à la coquille de masquer le bouton « + » tant qu'une modale
/// est ouverte, pour qu'il ne flotte jamais au-dessus d'elle.
final ValueNotifier<int> appModalDepth = ValueNotifier<int>(0);

Future<T?> trackModal<T>(Future<T?> Function() action) async {
  appModalDepth.value = appModalDepth.value + 1;
  try {
    return await action();
  } finally {
    appModalDepth.value = appModalDepth.value > 0 ? appModalDepth.value - 1 : 0;
  }
}
