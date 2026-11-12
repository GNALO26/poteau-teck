import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:poteau_teck/data/models/enums.dart';
import 'package:poteau_teck/data/sync/number_range_store.dart';

void main() {
  late Directory directory;

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('poteau_ranges_');
    Hive.init(directory.path);
  });

  tearDownAll(() async {
    await Hive.close();
    if (directory.existsSync()) {
      directory.deleteSync(recursive: true);
    }
  });

  test('uses a reserved range and asks for a new one when low', () async {
    final Box<dynamic> box = await Hive.openBox<dynamic>(
      'ranges_${DateTime.now().microsecondsSinceEpoch}',
    );
    addTearDown(() async {
      await box.deleteFromDisk();
    });

    final NumberRangeStore store = NumberRangeStore(box);

    await store.seedFromServer(<dynamic>[
      <String, dynamic>{
        'id': 'range-1',
        'document_type': 'invoice',
        'prefix': 'FAC',
        'start': 1,
        'end': 25,
      },
    ]);

    expect(store.remaining(DocumentType.invoice), 25);
    expect(await store.nextNumber(DocumentType.invoice), 'FAC-0001');
    expect(store.remaining(DocumentType.invoice), 24);
    expect(store.needsAllocation(DocumentType.invoice), isFalse);

    for (int index = 0; index < 6; index++) {
      await store.nextNumber(DocumentType.invoice);
    }

    expect(store.remaining(DocumentType.invoice), 18);
    expect(store.needsAllocation(DocumentType.invoice), isTrue);
    expect(await store.nextNumber(DocumentType.invoice), 'FAC-0008');
  });

  test('does not reuse a number after exhaustion', () async {
    final Box<dynamic> box = await Hive.openBox<dynamic>(
      'ranges_exhaust_${DateTime.now().microsecondsSinceEpoch}',
    );
    addTearDown(() async {
      await box.deleteFromDisk();
    });

    final NumberRangeStore store = NumberRangeStore(box);

    await store.seedFromServer(<dynamic>[
      <String, dynamic>{
        'id': 'range-small',
        'document_type': 'quote',
        'prefix': 'DEV',
        'start': 1,
        'end': 1,
      },
    ]);

    expect(await store.nextNumber(DocumentType.quote), 'DEV-0001');
    expect(await store.nextNumber(DocumentType.quote), isNull);
    expect(store.remaining(DocumentType.quote), 0);
  });
}
