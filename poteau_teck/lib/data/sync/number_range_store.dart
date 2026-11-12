import 'package:hive/hive.dart';

import '../models/enums.dart';

/// Plages de numéros réservées par cet appareil.
class NumberRangeStore {
  NumberRangeStore(this._appBox);

  final Box<dynamic> _appBox;

  static const String _key = 'number_ranges';

  Map<String, dynamic> _read() {
    final Object? raw = _appBox.get(_key);
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return <String, dynamic>{};
  }

  Future<void> _write(Map<String, dynamic> value) => _appBox.put(_key, value);

  Future<void> seedFromServer(Iterable<dynamic> ranges) async {
    final Map<String, dynamic> store = _read();

    for (final dynamic raw in ranges) {
      if (raw is! Map) continue;
      final Map<String, dynamic> range = Map<String, dynamic>.from(raw);
      final String? type = range['document_type'] as String?;
      final String? id = range['id'] as String?;
      final int? start = (range['start'] as num?)?.toInt();
      final int? end = (range['end'] as num?)?.toInt();

      if (type == null || id == null || start == null || end == null) {
        continue;
      }

      final List<dynamic> existing =
          (store[type] as List<dynamic>?) ?? <dynamic>[];

      final bool alreadyKnown = existing.any((dynamic item) {
        return item is Map && item['id'] == id;
      });

      if (!alreadyKnown) {
        existing.add(<String, dynamic>{
          'id': id,
          'prefix': range['prefix'] ?? _prefix(type),
          'start': start,
          'end': end,
          'next': start,
        });
      }

      store[type] = existing;
    }

    await _write(store);
  }

  Future<String?> nextNumber(DocumentType type) async {
    final Map<String, dynamic> store = _read();
    final List<dynamic> ranges =
        (store[type.name] as List<dynamic>?) ?? <dynamic>[];

    for (final dynamic raw in ranges) {
      if (raw is! Map) continue;
      final Map<String, dynamic> range = Map<String, dynamic>.from(raw);
      final int next = (range['next'] as num?)?.toInt() ?? 0;
      final int end = (range['end'] as num?)?.toInt() ?? 0;

      if (next > end) continue;

      final String prefix = (range['prefix'] as String?) ?? _prefix(type.name);
      final String number =
          '$prefix-${next.toString().padLeft(4, '0')}';

      range['next'] = next + 1;
      final int index = ranges.indexOf(raw);
      if (index >= 0) ranges[index] = range;
      store[type.name] = ranges;
      await _write(store);
      return number;
    }

    return null;
  }

  int remaining(DocumentType type) {
    final Map<String, dynamic> store = _read();
    final List<dynamic> ranges =
        (store[type.name] as List<dynamic>?) ?? <dynamic>[];

    int total = 0;
    for (final dynamic raw in ranges) {
      if (raw is! Map) continue;
      final int next = (raw['next'] as num?)?.toInt() ?? 0;
      final int end = (raw['end'] as num?)?.toInt() ?? 0;
      if (next <= end) total += end - next + 1;
    }
    return total;
  }

  bool needsAllocation(DocumentType type) => remaining(type) < 20;

  String _prefix(String type) => type == 'invoice' ? 'FAC' : 'DEV';
}
