import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../models/audit_entry.dart';
import '../models/client.dart';
import '../models/company_settings.dart';
import '../models/document_contact.dart';
import '../models/document_line.dart';
import '../models/enums.dart';
import '../models/material.dart';
import '../models/note.dart';
import '../models/payment.dart';
import '../models/rental_document.dart';
import '../models/stock_movement.dart';
import 'sync_models.dart';

/// Conversion entre les modèles Hive et le format JSON du serveur.
///
/// Le format est volontairement stable et en snake_case.
abstract final class SyncSerializer {
  static String date(DateTime value) {
    final String month = value.month.toString().padLeft(2, '0');
    final String day = value.day.toString().padLeft(2, '0');
    return '${value.year}-$month-$day';
  }

  static String instant(DateTime value) => value.toUtc().toIso8601String();

  static String hashPayload(Map<String, dynamic> payload) {
    final String canonical = jsonEncode(_canonical(payload));
    return sha256.convert(utf8.encode(canonical)).toString();
  }

  static Object? _canonical(Object? value) {
    if (value is Map) {
      final List<String> keys =
          value.keys.map((Object? key) => key.toString()).toList()..sort();
      final Map<String, Object?> out = <String, Object?>{};
      for (final String key in keys) {
        out[key] = _canonical(value[key]);
      }
      return out;
    }
    if (value is List) {
      return value.map(_canonical).toList();
    }
    return value;
  }

  static Map<String, dynamic> material(RentalMaterial material) {
    return <String, dynamic>{
      'id': material.id,
      'name': material.name,
      'detail': material.detail,
      'total_quantity': material.totalQuantity,
      'is_active': material.isActive,
      'created_at': instant(material.createdAt),
    };
  }

  static Map<String, dynamic> client(Client client) {
    return <String, dynamic>{
      'id': client.id,
      'type': client.type.name,
      'name': client.name,
      'ifu': client.ifu,
      'phone': client.phone,
      'whatsapp': client.whatsapp,
      'created_at': instant(client.createdAt),
      'client_updated_at': instant(client.updatedAt),
    };
  }

  static Map<String, dynamic> note(Note note) {
    return <String, dynamic>{
      'id': note.id,
      'text': note.text,
      'author': note.author,
      'author_role': note.authorRole.name,
      'created_at': instant(note.createdAt),
    };
  }

  static Map<String, dynamic> settings(CompanySettings settings) {
    return <String, dynamic>{
      'id': 1,
      'name': settings.name,
      'activities': settings.activities,
      'address': settings.address,
      'phone1': settings.phone1,
      'phone2': settings.phone2,
      'email': settings.email,
      'rccm': settings.rccm,
      'ifu': settings.ifu,
      'footer_text': settings.footerText,
      'contract_text': settings.contractText,
      'logo_base64': settings.logoBytes == null
          ? null
          : base64Encode(settings.logoBytes!),
      'logo_file_name': settings.logoFileName,
      'accent_color_value': settings.accentColorValue,
      'owner_name': settings.ownerName,
      'employee_name': settings.employeeName,
    };
  }

  static Map<String, dynamic> document(
    RentalDocument document, {
    String? updatedAt,
  }) {
    final List<Map<String, dynamic>> returns = <Map<String, dynamic>>[];
    final List<Map<String, dynamic>> lines = <Map<String, dynamic>>[];

    for (final DocumentLine line in document.lines) {
      for (final LineReturn item in line.returns) {
        returns.add(<String, dynamic>{
          'id': item.id,
          'line_id': line.id,
          'quantity': item.quantity,
          'date': date(item.date),
          'user_name': item.userName,
          'created_at': instant(item.date),
        });
      }

      lines.add(<String, dynamic>{
        'id': line.id,
        'material_id': line.materialId,
        'designation': line.designation,
        'detail': line.detail,
        'quantity': line.quantity,
        'price_mode': line.priceMode.name,
        'unit_price': line.unitPrice,
        'days': line.days,
        'period_label': line.periodLabel,
        'sold': line.sold,
      });
    }

    return <String, dynamic>{
      'id': document.id,
      'type': document.type.name,
      'number': document.number,
      'client_id': document.clientId,
      'client_name': document.clientName,
      'client_type': document.clientType.name,
      'client_ifu': document.clientIfu,
      'client_phone': document.clientPhone,
      'client_whatsapp': document.clientWhatsapp,
      'site': document.site,
      'departure_date': date(document.departureDate),
      'planned_return_date': date(document.plannedReturnDate),
      'slab_date': document.slabDate == null ? null : date(document.slabDate!),
      'transport': document.transport,
      'contract_enabled': document.contractEnabled,
      'contract_text': document.contractText,
      'other_info': document.otherInfo,
      'deposit': document.deposit,
      'discount': document.discount,
      'status': document.status.name,
      'valid_until':
          document.validUntil == null ? null : date(document.validUntil!),
      'origin_document_id': document.originDocumentId,
      'created_by': document.createdBy,
      'created_at': instant(document.createdAt),
      'closed_at':
          document.closedAt == null ? null : instant(document.closedAt!),
      'is_deleted': document.isDeleted,
      'stock_to_verify': document.stockToVerify,
      'client_updated_at':
          updatedAt ?? instant(document.closedAt ?? document.createdAt),
      'lines': lines,
      'contacts': document.contacts
          .map((DocumentContact contact) => <String, dynamic>{
                'role': contact.role,
                'name': contact.name,
                'phone': contact.phone,
              })
          .toList(),
      'payments': document.payments
          .map((Payment payment) => <String, dynamic>{
                'id': payment.id,
                'amount': payment.amount,
                'date': date(payment.date),
                'user_name': payment.userName,
                'created_at': instant(payment.date),
              })
          .toList(),
      'returns': returns,
    };
  }

  static Map<String, dynamic> auditEntry(AuditEntry entry) {
    return <String, dynamic>{
      'id': entry.id,
      'document_id': entry.documentId.isEmpty ? null : entry.documentId,
      'at': instant(entry.at),
      'user_name': entry.userName,
      'field': entry.field,
      'old_value': entry.oldValue,
      'new_value': entry.newValue,
    };
  }

  static Map<String, dynamic> stockMovement(StockMovement movement) {
    return <String, dynamic>{
      'id': movement.id,
      'material_id':
          movement.materialId.isEmpty ? null : movement.materialId,
      'type': movement.type.name,
      'quantity': movement.quantity,
      'document_id': movement.documentId,
      'document_number': movement.documentNumber,
      'date': instant(movement.date),
      'user_name': movement.userName,
    };
  }

  static RentalMaterial materialFrom(Map<String, dynamic> payload) {
    return RentalMaterial(
      id: _string(payload['id']),
      name: _string(payload['name']),
      detail: _nullableString(payload['detail']),
      totalQuantity: _int(payload['total_quantity']),
      createdAt: _instant(payload['created_at']) ?? DateTime.now(),
      isActive: payload['is_active'] != false,
    );
  }

  static Client clientFrom(Map<String, dynamic> payload) {
    return Client(
      id: _string(payload['id']),
      type: _enumByName(
        ClientType.values,
        payload['type'],
        ClientType.individual,
      ),
      name: _string(payload['name']),
      ifu: _nullableString(payload['ifu']),
      phone: _nullableString(payload['phone']),
      whatsapp: _nullableString(payload['whatsapp']),
      createdAt: _instant(payload['created_at']) ?? DateTime.now(),
      updatedAt: _instant(payload['client_updated_at']) ?? DateTime.now(),
    );
  }

  static Note noteFrom(Map<String, dynamic> payload) {
    return Note(
      id: _string(payload['id']),
      text: _string(payload['text']),
      author: _string(payload['author']),
      authorRole: _enumByName(
        UserRole.values,
        payload['author_role'],
        UserRole.owner,
      ),
      createdAt: _instant(payload['created_at']) ?? DateTime.now(),
    );
  }

  static CompanySettings settingsFrom(
    Map<String, dynamic> payload,
    CompanySettings current,
  ) {
    return CompanySettings(
      name: _string(payload['name'], fallback: current.name),
      activities:
          _nullableString(payload['activities']) ?? current.activities,
      address: _nullableString(payload['address']) ?? current.address,
      phone1: _nullableString(payload['phone1']) ?? current.phone1,
      phone2: _nullableString(payload['phone2']) ?? current.phone2,
      email: _nullableString(payload['email']) ?? current.email,
      rccm: _nullableString(payload['rccm']) ?? current.rccm,
      ifu: _nullableString(payload['ifu']) ?? current.ifu,
      footerText: _nullableString(payload['footer_text']) ?? current.footerText,
      contractText:
          _nullableString(payload['contract_text']) ?? current.contractText,
      logoBytes: _decodeLogo(payload['logo_base64']),
      logoFileName: _nullableString(payload['logo_file_name']),
      accentColorValue:
          _int(payload['accent_color_value'], fallback: current.accentColorValue),
      ownerName: _nullableString(payload['owner_name']) ?? current.ownerName,
      employeeName:
          _nullableString(payload['employee_name']) ?? current.employeeName,
      facNext: current.facNext,
      devNext: current.devNext,
      updatedAt:
          _instant(payload['client_updated_at']) ?? DateTime.now(),
    );
  }

  static RentalDocument documentFrom(Map<String, dynamic> payload) {
    final Map<String, List<LineReturn>> returnsByLine =
        <String, List<LineReturn>>{};

    final List<dynamic> topLevelReturns =
        (payload['returns'] as List<dynamic>?) ?? const <dynamic>[];

    for (final dynamic raw in topLevelReturns) {
      if (raw is! Map) continue;
      final Map<String, dynamic> item = Map<String, dynamic>.from(raw);
      final String lineId = _string(item['line_id']);
      returnsByLine.putIfAbsent(lineId, () => <LineReturn>[]).add(
            LineReturn(
              id: _string(item['id']),
              quantity: _int(item['quantity']),
              date: _date(item['date']) ?? DateTime.now(),
              userName: _string(item['user_name']),
            ),
          );
    }

    final List<DocumentLine> lines = <DocumentLine>[];
    final List<dynamic> rawLines =
        (payload['lines'] as List<dynamic>?) ?? const <dynamic>[];

    for (final dynamic raw in rawLines) {
      if (raw is! Map) continue;
      final Map<String, dynamic> item = Map<String, dynamic>.from(raw);
      final String lineId = _string(item['id']);

      final List<LineReturn> nested = <LineReturn>[];
      final List<dynamic> rawReturns =
          (item['returns'] as List<dynamic>?) ?? const <dynamic>[];
      for (final dynamic rawReturn in rawReturns) {
        if (rawReturn is! Map) continue;
        final Map<String, dynamic> value =
            Map<String, dynamic>.from(rawReturn);
        nested.add(LineReturn(
          id: _string(value['id']),
          quantity: _int(value['quantity']),
          date: _date(value['date']) ?? DateTime.now(),
          userName: _string(value['user_name']),
        ));
      }

      lines.add(DocumentLine(
        id: lineId,
        materialId: _nullableString(item['material_id']),
        designation: _string(item['designation']),
        detail: _nullableString(item['detail']),
        quantity: _int(item['quantity'], fallback: 1),
        priceMode: _enumByName(
          PriceMode.values,
          item['price_mode'],
          PriceMode.day,
        ),
        unitPrice: _int(item['unit_price']),
        days: _int(item['days']),
        periodLabel: _nullableString(item['period_label']),
        sold: item['sold'] == true,
        returns: returnsByLine[lineId] ?? nested,
      ));
    }

    final List<Payment> payments = <Payment>[];
    for (final dynamic raw
        in (payload['payments'] as List<dynamic>?) ?? const <dynamic>[]) {
      if (raw is! Map) continue;
      final Map<String, dynamic> item = Map<String, dynamic>.from(raw);
      payments.add(Payment(
        id: _string(item['id']),
        amount: _int(item['amount']),
        date: _date(item['date']) ?? DateTime.now(),
        userName: _string(item['user_name']),
      ));
    }

    final List<DocumentContact> contacts = <DocumentContact>[];
    for (final dynamic raw
        in (payload['contacts'] as List<dynamic>?) ?? const <dynamic>[]) {
      if (raw is! Map) continue;
      final Map<String, dynamic> item = Map<String, dynamic>.from(raw);
      contacts.add(DocumentContact(
        role: _string(item['role']),
        name: _string(item['name']),
        phone: _string(item['phone']),
      ));
    }

    final DateTime departure =
        _date(payload['departure_date']) ?? DateTime.now();
    final DateTime plannedReturn =
        _date(payload['planned_return_date']) ?? departure;

    return RentalDocument(
      id: _string(payload['id']),
      type: _enumByName(
        DocumentType.values,
        payload['type'],
        DocumentType.invoice,
      ),
      number: _string(payload['number']),
      clientId: _nullableString(payload['client_id']),
      clientName: _string(payload['client_name']),
      clientType: _enumByName(
        ClientType.values,
        payload['client_type'],
        ClientType.individual,
      ),
      clientIfu: _nullableString(payload['client_ifu']),
      clientPhone: _nullableString(payload['client_phone']),
      clientWhatsapp: _nullableString(payload['client_whatsapp']),
      site: _nullableString(payload['site']),
      departureDate: departure,
      plannedReturnDate: plannedReturn,
      slabDate: _date(payload['slab_date']),
      transport: _nullableString(payload['transport']),
      contractEnabled: payload['contract_enabled'] == true,
      contractText: _nullableString(payload['contract_text']),
      otherInfo: _nullableString(payload['other_info']),
      deposit: _int(payload['deposit']),
      discount: _int(payload['discount']),
      status: _enumByName(
        DocumentStatus.values,
        payload['status'],
        DocumentStatus.open,
      ),
      validUntil: _date(payload['valid_until']),
      originDocumentId: _nullableString(payload['origin_document_id']),
      createdBy: _string(payload['created_by']),
      createdAt: _instant(payload['created_at']) ?? DateTime.now(),
      closedAt: _instant(payload['closed_at']),
      isDeleted: payload['is_deleted'] == true,
      stockToVerify: payload['stock_to_verify'] == true,
      contacts: contacts,
      lines: lines,
      payments: payments,
    );
  }

  static AuditEntry auditFrom(Map<String, dynamic> payload) {
    return AuditEntry(
      id: _string(payload['id']),
      documentId: _nullableString(payload['document_id']) ?? '',
      at: _instant(payload['at']) ?? DateTime.now(),
      userName: _string(payload['user_name']),
      field: _string(payload['field']),
      oldValue: _nullableString(payload['old_value']),
      newValue: _nullableString(payload['new_value']),
    );
  }

  static StockMovement stockMovementFrom(Map<String, dynamic> payload) {
    return StockMovement(
      id: _string(payload['id']),
      materialId: _nullableString(payload['material_id']) ?? '',
      type: _enumByName(
        StockMovementType.values,
        payload['type'],
        StockMovementType.out,
      ),
      quantity: _int(payload['quantity']),
      documentId: _nullableString(payload['document_id']),
      documentNumber: _nullableString(payload['document_number']),
      date: _instant(payload['date']) ?? DateTime.now(),
      userName: _string(payload['user_name']),
    );
  }

  static List<OfflineCode> offlineCodesFrom(Iterable<dynamic> rawCodes) {
    return rawCodes
        .whereType<Map>()
        .map((Map<dynamic, dynamic> raw) =>
            OfflineCode.fromMap(Map<String, dynamic>.from(raw)))
        .toList();
  }

  static String _string(Object? value, {String fallback = ''}) {
    if (value == null) return fallback;
    final String result = value.toString();
    return result.isEmpty ? fallback : result;
  }

  static String? _nullableString(Object? value) {
    if (value == null) return null;
    final String result = value.toString().trim();
    return result.isEmpty ? null : result;
  }

  static int _int(Object? value, {int fallback = 0}) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  static DateTime? _date(Object? value) {
    if (value is! String || value.isEmpty) return null;
    return DateTime.tryParse(value);
  }

  static DateTime? _instant(Object? value) {
    if (value is! String || value.isEmpty) return null;
    return DateTime.tryParse(value)?.toLocal();
  }

  static Uint8List? _decodeLogo(Object? value) {
    if (value is! String || value.isEmpty) return null;
    try {
      return base64Decode(value);
    } catch (_) {
      return null;
    }
  }

  static T _enumByName<T extends Enum>(
    List<T> values,
    Object? name,
    T fallback,
  ) {
    final String? value = name?.toString();
    for (final T item in values) {
      if (item.name == value) return item;
    }
    return fallback;
  }
}
