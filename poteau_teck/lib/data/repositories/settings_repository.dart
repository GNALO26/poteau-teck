import 'package:hive/hive.dart';

import '../models/company_settings.dart';

abstract class SettingsRepository {
  CompanySettings current();

  Stream<CompanySettings> watch();

  Future<void> save(CompanySettings settings);
}

class HiveSettingsRepository implements SettingsRepository {
  HiveSettingsRepository(this._box);

  static const String _key = 'company';

  final Box<CompanySettings> _box;

  @override
  CompanySettings current() {
    return _box.get(_key) ?? CompanySettings();
  }

  @override
  Stream<CompanySettings> watch() async* {
    yield current();
    await for (final _ in _box.watch()) {
      yield current();
    }
  }

  @override
  Future<void> save(CompanySettings settings) async {
    await _box.put(_key, settings);
  }
}
