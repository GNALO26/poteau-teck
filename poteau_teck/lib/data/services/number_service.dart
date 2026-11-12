import '../../core/config/sync_config.dart';
import '../../core/utils/result.dart';
import '../models/models.dart';
import '../repositories/document_repository.dart';
import '../repositories/settings_repository.dart';
import '../sync/number_range_store.dart';

/// Numérotation locale FAC-0001 / DEV-0001, ou plages réservées par le
/// serveur quand la synchronisation est configurée.
class NumberService {
  NumberService({
    required SettingsRepository settings,
    required DocumentRepository documents,
    NumberRangeStore? ranges,
  })  : _settings = settings,
        _documents = documents,
        _ranges = ranges;

  final SettingsRepository _settings;
  final DocumentRepository _documents;
  final NumberRangeStore? _ranges;

  Future<Result<String>> next(DocumentType type) async {
    final NumberRangeStore? ranges = _ranges;

    if (SyncConfig.enabled && ranges != null) {
      final String? reserved = await ranges.nextNumber(type);

      if (reserved != null) {
        return Ok<String>(reserved);
      }

      return const Err<String>(
        'Plage de numéros épuisée. Connectez-vous à internet pour obtenir '
        'une nouvelle plage, puis réessayez.',
      );
    }

    final CompanySettings current = _settings.current();
    int value = type.isInvoice ? current.facNext : current.devNext;

    final Set<String> used = _documents
        .getAll(includeDeleted: true)
        .map((RentalDocument document) => document.number)
        .toSet();

    String candidate;
    do {
      candidate = '${type.prefix}-${value.toString().padLeft(4, '0')}';
      value++;
    } while (used.contains(candidate));

    final CompanySettings updated = type.isInvoice
        ? current.copyWith(facNext: value)
        : current.copyWith(devNext: value);
    await _settings.save(updated);
    return Ok<String>(candidate);
  }
}
