import 'enums.dart';

/// Utilisateur connecté. Les codes ne sont jamais conservés en clair :
/// seul leur hachage vit dans le stockage sécurisé.
class AppUser {
  const AppUser({required this.role});

  final UserRole role;

  bool get isOwner => role == UserRole.owner;

  bool get isEmployee => role == UserRole.employee;
}
