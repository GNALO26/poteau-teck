import 'package:hive/hive.dart';

import 'enums.dart';

part 'note.g.dart';

/// Note libre, horodatée et signée par son auteur.
@HiveType(typeId: 8)
class Note {
  Note({
    this.id = '',
    this.text = '',
    this.author = '',
    this.authorRole = UserRole.owner,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  @HiveField(0)
  String id;

  @HiveField(1)
  String text;

  @HiveField(2)
  String author;

  @HiveField(3)
  UserRole authorRole;

  @HiveField(4)
  DateTime createdAt;
}
