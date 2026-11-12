import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/company_settings.dart';
import 'storage_providers.dart';

final StreamProvider<CompanySettings> settingsAsyncProvider =
    StreamProvider<CompanySettings>(
  (Ref ref) => ref.watch(settingsRepositoryProvider).watch(),
);

/// Accès synchrone aux paramètres, avec repli sur les valeurs enregistrées.
final Provider<CompanySettings> settingsProvider = Provider<CompanySettings>(
  (Ref ref) {
    final AsyncValue<CompanySettings> async = ref.watch(settingsAsyncProvider);
    return async.valueOrNull ?? ref.watch(settingsRepositoryProvider).current();
  },
);
