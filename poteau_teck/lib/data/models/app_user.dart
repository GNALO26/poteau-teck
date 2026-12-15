import 'company_settings.dart';
import 'enums.dart';

/// Utilisateur connecté. Les codes ne sont jamais conservés en clair :
/// seul leur hachage vit dans le stockage sécurisé.
class AppUser {
  const AppUser({
    required this.role,
    this.id = '',
    this.name = '',
  });

  final String id;
  final String name;
  final UserRole role;

  bool get isOwner => role == UserRole.owner;

  bool get isEmployee => role == UserRole.employee;

  /// Nom affiché : le nom nominatif de l'utilisateur connecté, ou à défaut
  /// les noms génériques des paramètres (mode local / ancienne version).
  String resolveDisplayName(CompanySettings settings) {
    final String trimmed = name.trim();
    if (trimmed.isNotEmpty) return trimmed;
    return isOwner ? settings.ownerDisplayName : settings.employeeDisplayName;
  }
}
