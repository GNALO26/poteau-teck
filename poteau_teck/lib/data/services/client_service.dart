import 'package:uuid/uuid.dart';

import '../../core/utils/contact_utils.dart';
import '../../core/utils/result.dart';
import '../models/models.dart';
import '../repositories/client_repository.dart';

/// Gère la fiche client, y compris la mise à jour automatique depuis
/// un document (sans créer de doublon quand c'est possible).
class ClientService {
  ClientService(this._repository);

  final ClientRepository _repository;
  final Uuid _uuid = const Uuid();

  Future<Result<Client>> save(Client client, {required bool isNew}) async {
    final String name = client.name.trim();
    if (name.isEmpty) {
      return const Err<Client>('Indiquez le nom du client.');
    }

    final DateTime now = DateTime.now();
    final Client value = Client(
      id: isNew || client.id.trim().isEmpty ? _uuid.v4() : client.id,
      type: client.type,
      name: name,
      ifu: _clean(client.ifu),
      phone: _clean(client.phone),
      whatsapp: _clean(client.whatsapp),
      createdAt: isNew || client.createdAt.year < 2000 ? now : client.createdAt,
      updatedAt: now,
    );
    await _repository.save(value);
    return Ok<Client>(value);
  }

  /// Met à jour la fiche liée au document, ou la crée.
  Future<Client> upsertForDocument({
    String? clientId,
    required ClientType type,
    required String name,
    String? ifu,
    String? phone,
    String? whatsapp,
  }) async {
    final String cleanName = name.trim();
    Client? existing = clientId == null ? null : _repository.findById(clientId);

    if (existing == null) {
      final String? phoneDigits = _digitsOrNull(phone);
      final String normalizedName = cleanName.toLowerCase();
      for (final Client client in _repository.getAll()) {
        final bool samePhone = phoneDigits != null &&
            (_digitsOrNull(client.phone) == phoneDigits ||
                _digitsOrNull(client.whatsapp) == phoneDigits);
        final bool sameName =
            client.name.trim().toLowerCase() == normalizedName;
        if (samePhone || (phoneDigits == null && sameName)) {
          existing = client;
          break;
        }
      }
    }

    final DateTime now = DateTime.now();
    final Client value = Client(
      id: existing?.id ?? _uuid.v4(),
      type: type,
      name: cleanName,
      ifu: _clean(ifu),
      phone: _clean(phone),
      whatsapp: _clean(whatsapp),
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );
    await _repository.save(value);
    return value;
  }

  String? _clean(String? value) {
    final String trimmed = (value ?? '').trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  String? _digitsOrNull(String? value) {
    final String digits = ContactLinks.digits(value);
    return digits.isEmpty ? null : digits;
  }
}
