import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/client.dart';
import 'storage_providers.dart';

final StreamProvider<List<Client>> clientsAsyncProvider =
    StreamProvider<List<Client>>(
  (Ref ref) => ref.watch(clientRepositoryProvider).watchAll(),
);

final Provider<List<Client>> clientsProvider = Provider<List<Client>>(
  (Ref ref) => ref.watch(clientsAsyncProvider).valueOrNull ?? const <Client>[],
);

final clientByIdProvider = Provider.family<Client?, String>(
  (Ref ref, String id) {
    for (final Client client in ref.watch(clientsProvider)) {
      if (client.id == id) return client;
    }
    return null;
  },
);
