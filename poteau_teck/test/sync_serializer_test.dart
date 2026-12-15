import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:poteau_teck/data/models/company_settings.dart';
import 'package:poteau_teck/data/models/document_contact.dart';
import 'package:poteau_teck/data/models/document_line.dart';
import 'package:poteau_teck/data/models/enums.dart';
import 'package:poteau_teck/data/models/material.dart';
import 'package:poteau_teck/data/models/payment.dart';
import 'package:poteau_teck/data/models/rental_document.dart';
import 'package:poteau_teck/data/sync/sync_models.dart';
import 'package:poteau_teck/data/sync/sync_serializer.dart';

void main() {
  test('material serialization round-trips', () {
    final RentalMaterial material = RentalMaterial(
      id: 'mat-1',
      name: 'Chandelle 3,20 m',
      detail: 'Acier',
      totalQuantity: 120,
      createdAt: DateTime(2026, 11, 1, 10, 30),
      isActive: true,
    );

    final Map<String, dynamic> payload = SyncSerializer.material(material);
    final RentalMaterial parsed = SyncSerializer.materialFrom(payload);

    expect(parsed.id, material.id);
    expect(parsed.name, material.name);
    expect(parsed.totalQuantity, 120);
    expect(parsed.isActive, isTrue);
    expect(SyncSerializer.date(parsed.createdAt), '2026-11-01');
  });

  test('document serialization keeps lines, payments and returns', () {
    final DateTime departure = DateTime(2026, 11, 1);
    final LineReturn lineReturn = LineReturn(
      id: 'ret-1',
      quantity: 1,
      date: DateTime(2026, 11, 5),
      userName: 'Armel',
    );
    final DocumentLine line = DocumentLine(
      id: 'line-1',
      materialId: 'mat-1',
      designation: 'Chandelle',
      quantity: 2,
      priceMode: PriceMode.day,
      unitPrice: 5000,
      days: 4,
      returns: <LineReturn>[lineReturn],
    );
    final RentalDocument document = RentalDocument(
      id: 'doc-1',
      type: DocumentType.invoice,
      number: 'FAC-0001',
      clientName: 'Client test',
      clientPhone: '+229 97000000',
      departureDate: departure,
      plannedReturnDate: departure.add(const Duration(days: 7)),
      lines: <DocumentLine>[line],
      payments: <Payment>[
        Payment(
          id: 'pay-1',
          amount: 4000,
          date: DateTime(2026, 11, 3),
          userName: 'Armel',
        ),
      ],
      contacts: <DocumentContact>[
        DocumentContact(role: 'Maçon', name: 'Paul', phone: '+229 96000000'),
      ],
    );

    final Map<String, dynamic> payload = SyncSerializer.document(
      document,
      updatedAt: '2026-11-01T10:00:00.000Z',
    );

    expect(payload['lines'], hasLength(1));
    expect(payload['returns'], hasLength(1));
    expect(payload['payments'], hasLength(1));
    expect(payload['contacts'], hasLength(1));

    final RentalDocument parsed = SyncSerializer.documentFrom(
      Map<String, dynamic>.from(jsonDecode(jsonEncode(payload)) as Map),
    );

    expect(parsed.id, document.id);
    expect(parsed.number, 'FAC-0001');
    expect(parsed.lines, hasLength(1));
    expect(parsed.lines.first.amount, 40000);
    expect(parsed.lines.first.returns, hasLength(1));
    expect(parsed.lines.first.remainingQuantity, 1);
    expect(parsed.payments, hasLength(1));
    expect(parsed.payments.first.amount, 4000);
    expect(parsed.contacts, hasLength(1));
    expect(parsed.contacts.first.role, 'Maçon');
  });

  test('settings round-trip preserves local numbering counters', () {
    final CompanySettings current = CompanySettings(
      name: 'ETS POTEAU TECK',
      facNext: 42,
      devNext: 17,
    );

    final Map<String, dynamic> payload = <String, dynamic>{
      'name': 'ETS POTEAU TECK',
      'activities': 'Location',
      'address': 'Savè',
      'phone1': '+229 97 00 00 00',
      'phone2': null,
      'email': 'contact@example.com',
      'rccm': 'RCCM',
      'ifu': 'IFU',
      'footer_text': 'Merci',
      'contract_text': 'Contrat',
      'logo_base64': base64Encode(Uint8List.fromList(<int>[1, 2, 3])),
      'logo_file_name': 'logo.png',
      'accent_color_value': 0xFF1F7A4D,
      'owner_name': 'Armel',
      'employee_name': 'Employé',
      'client_updated_at': '2026-11-01T10:00:00.000Z',
    };

    final CompanySettings parsed = SyncSerializer.settingsFrom(payload, current);

    expect(parsed.name, 'ETS POTEAU TECK');
    expect(parsed.email, 'contact@example.com');
    expect(parsed.logoBytes, isNotNull);
    expect(parsed.facNext, 42);
    expect(parsed.devNext, 17);
  });

  test('payload hash is independent of map key order', () {
    final String first = SyncSerializer.hashPayload(<String, dynamic>{
      'b': 2,
      'a': <String, dynamic>{'d': 4, 'c': 3},
    });
    final String second = SyncSerializer.hashPayload(<String, dynamic>{
      'a': <String, dynamic>{'c': 3, 'd': 4},
      'b': 2,
    });

    expect(first, second);
    expect(first, hasLength(64));
  });

  test('offline code keeps nominative identity and active flag', () {
    final OfflineCode code = OfflineCode.fromMap(<String, dynamic>{
      'id': 'user-1',
      'role': 'employee',
      'name': 'Awa Dossou',
      'is_active': true,
      'offline_salt': 'salt',
      'offline_hash': 'hash',
      'code_version': 2,
      'must_change_code': false,
      'updated_at': '2026-12-15T10:00:00+00:00',
    });

    expect(code.id, 'user-1');
    expect(code.role, 'employee');
    expect(code.name, 'Awa Dossou');
    expect(code.isActive, isTrue);
    expect(code.codeVersion, 2);

    final OfflineCode inactive = OfflineCode.fromMap(<String, dynamic>{
      ...code.toMap(),
      'is_active': false,
    });
    expect(inactive.isActive, isFalse);
    expect(inactive.id, 'user-1');

    final OfflineCode legacy = OfflineCode.fromMap(<String, dynamic>{
      'role': 'owner',
      'offline_salt': 's',
      'offline_hash': 'h',
    });
    expect(legacy.id, 'owner');
    expect(legacy.name, isEmpty);
    expect(legacy.isActive, isTrue);
  });
}
