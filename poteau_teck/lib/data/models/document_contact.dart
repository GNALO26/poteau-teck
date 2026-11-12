import 'package:hive/hive.dart';

part 'document_contact.g.dart';

/// Contact facultatif sur le chantier (maçon, coffreur, transporteur).
@HiveType(typeId: 6)
class DocumentContact {
  DocumentContact({
    this.role = '',
    this.name = '',
    this.phone = '',
  });

  @HiveField(0)
  String role;

  @HiveField(1)
  String name;

  @HiveField(2)
  String phone;

  static const List<String> roles = <String>[
    'Maçon',
    'Coffreur',
    'Transporteur'
  ];

  bool get isEmpty => name.trim().isEmpty && phone.trim().isEmpty;

  bool get isNotEmpty => !isEmpty;

  String get display {
    final String n = name.trim();
    final String p = phone.trim();
    if (n.isNotEmpty && p.isNotEmpty) return '$n · $p';
    if (n.isNotEmpty) return n;
    if (p.isNotEmpty) return p;
    return '–';
  }
}
