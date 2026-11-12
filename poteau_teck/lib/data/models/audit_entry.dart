import 'package:hive/hive.dart';

part 'audit_entry.g.dart';

/// Entrée du journal des modifications d'un document.
/// Seul le propriétaire peut le consulter.
@HiveType(typeId: 9)
class AuditEntry {
  AuditEntry({
    this.id = '',
    this.documentId = '',
    DateTime? at,
    this.userName = '',
    this.field = '',
    this.oldValue,
    this.newValue,
  }) : at = at ?? DateTime.now();

  @HiveField(0)
  String id;

  @HiveField(1)
  String documentId;

  @HiveField(2)
  DateTime at;

  @HiveField(3)
  String userName;

  @HiveField(4)
  String field;

  @HiveField(5)
  String? oldValue;

  @HiveField(6)
  String? newValue;

  String get summary {
    if (oldValue == null || oldValue!.isEmpty) return newValue ?? '';
    if (newValue == null || newValue!.isEmpty) return oldValue!;
    return '$oldValue → $newValue';
  }
}
