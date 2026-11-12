import 'package:uuid/uuid.dart';

import '../../core/utils/currency.dart';
import '../../core/utils/date_utils.dart';
import '../models/models.dart';
import '../repositories/audit_repository.dart';

/// Journalise les modifications d'un document, champ par champ.
class AuditService {
  AuditService(this._repository);

  final AuditRepository _repository;
  final Uuid _uuid = const Uuid();

  Future<void> log({
    required String documentId,
    required String userName,
    required String field,
    String? oldValue,
    String? newValue,
    DateTime? at,
  }) async {
    await _repository.add(
      AuditEntry(
        id: _uuid.v4(),
        documentId: documentId,
        at: at ?? DateTime.now(),
        userName: userName,
        field: field,
        oldValue: oldValue,
        newValue: newValue,
      ),
    );
  }

  Future<void> logDiff(
    RentalDocument before,
    RentalDocument after, {
    required String userName,
    DateTime? at,
  }) async {
    final DateTime moment = at ?? DateTime.now();
    final List<AuditEntry> entries = <AuditEntry>[];

    void compare(String field, String? oldValue, String? newValue) {
      final String? o = _normalize(oldValue);
      final String? n = _normalize(newValue);
      if (o == n) return;
      entries.add(
        AuditEntry(
          id: _uuid.v4(),
          documentId: before.id,
          at: moment,
          userName: userName,
          field: field,
          oldValue: o,
          newValue: n,
        ),
      );
    }

    compare('Client', before.clientName, after.clientName);
    compare('Type de client', before.clientType.label, after.clientType.label);
    compare('IFU client', before.clientIfu, after.clientIfu);
    compare('Téléphone', before.clientPhone, after.clientPhone);
    compare('WhatsApp', before.clientWhatsapp, after.clientWhatsapp);
    compare('Chantier', before.site, after.site);
    compare(
      'Date de départ',
      AppDate.format(before.departureDate),
      AppDate.format(after.departureDate),
    );
    compare(
      'Retour prévu',
      AppDate.format(before.plannedReturnDate),
      AppDate.format(after.plannedReturnDate),
    );
    compare(
      'Date de la dalle',
      before.slabDate == null ? null : AppDate.format(before.slabDate),
      after.slabDate == null ? null : AppDate.format(after.slabDate),
    );
    compare('Transport', before.transport, after.transport);
    compare('Remise', formatFcfa(before.discount), formatFcfa(after.discount));
    compare('Caution', formatFcfa(before.deposit), formatFcfa(after.deposit));
    compare(
      'Contrat de location',
      before.contractEnabled ? 'Activé' : 'Désactivé',
      after.contractEnabled ? 'Activé' : 'Désactivé',
    );
    if (before.contractEnabled && after.contractEnabled) {
      compare('Texte du contrat', before.contractText, after.contractText);
    }
    compare('Autres informations', before.otherInfo, after.otherInfo);
    compare(
      'Contacts du chantier',
      _contactsSummary(before.contacts),
      _contactsSummary(after.contacts),
    );
    compare(
      'Validité du devis',
      before.validUntil == null ? null : AppDate.format(before.validUntil),
      after.validUntil == null ? null : AppDate.format(after.validUntil),
    );

    final Map<String, DocumentLine> beforeLines = <String, DocumentLine>{
      for (final DocumentLine line in before.lines) line.id: line,
    };
    final Map<String, DocumentLine> afterLines = <String, DocumentLine>{
      for (final DocumentLine line in after.lines) line.id: line,
    };

    for (final DocumentLine oldLine in before.lines) {
      if (!afterLines.containsKey(oldLine.id)) {
        entries.add(
          AuditEntry(
            id: _uuid.v4(),
            documentId: before.id,
            at: moment,
            userName: userName,
            field: 'Ligne retirée',
            oldValue: _lineSummary(oldLine),
          ),
        );
      }
    }

    for (final DocumentLine newLine in after.lines) {
      final DocumentLine? oldLine = beforeLines[newLine.id];
      if (oldLine == null) {
        entries.add(
          AuditEntry(
            id: _uuid.v4(),
            documentId: before.id,
            at: moment,
            userName: userName,
            field: 'Ligne ajoutée',
            newValue: _lineSummary(newLine),
          ),
        );
      } else if (_lineFingerprint(oldLine) != _lineFingerprint(newLine)) {
        entries.add(
          AuditEntry(
            id: _uuid.v4(),
            documentId: before.id,
            at: moment,
            userName: userName,
            field: 'Ligne modifiée',
            oldValue: _lineSummary(oldLine),
            newValue: _lineSummary(newLine),
          ),
        );
      }
    }

    for (final AuditEntry entry in entries) {
      await _repository.add(entry);
    }
  }

  String? _contactsSummary(List<DocumentContact> contacts) {
    final List<String> values = contacts
        .where((DocumentContact contact) => contact.isNotEmpty)
        .map(
            (DocumentContact contact) => '${contact.role} : ${contact.display}')
        .toList();
    return values.isEmpty ? null : values.join(' · ');
  }

  String _lineSummary(DocumentLine line) {
    final String period = line.periodDisplay;
    return '${line.quantity} × ${line.designation} · $period · '
        '${formatFcfa(line.amount)}${line.sold ? ' · vendue' : ''}';
  }

  String _lineFingerprint(DocumentLine line) {
    return <Object?>[
      line.materialId,
      line.designation,
      line.detail,
      line.quantity,
      line.priceMode,
      line.unitPrice,
      line.days,
      line.periodLabel,
      line.sold,
    ].join('|');
  }

  String? _normalize(String? value) {
    if (value == null) return null;
    final String trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}
