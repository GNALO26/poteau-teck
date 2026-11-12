import 'package:hive/hive.dart';

import '../models/client.dart';

abstract class ClientRepository {
  Stream<List<Client>> watchAll();

  List<Client> getAll();

  Client? findById(String id);

  Future<void> save(Client client);

  Future<void> delete(String id);
}

class HiveClientRepository implements ClientRepository {
  HiveClientRepository(this._box);

  final Box<Client> _box;

  @override
  Stream<List<Client>> watchAll() async* {
    yield getAll();
    await for (final _ in _box.watch()) {
      yield getAll();
    }
  }

  @override
  List<Client> getAll() {
    final List<Client> list = _box.values.toList();
    list.sort(
      (Client a, Client b) =>
          a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    return list;
  }

  @override
  Client? findById(String id) => _box.get(id);

  @override
  Future<void> save(Client client) => _box.put(client.id, client);

  @override
  Future<void> delete(String id) => _box.delete(id);
}
