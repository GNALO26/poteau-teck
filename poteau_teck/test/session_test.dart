import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poteau_teck/core/constants.dart';
import 'package:poteau_teck/data/models/app_user.dart';
import 'package:poteau_teck/data/models/enums.dart';
import 'package:poteau_teck/data/services/secure_session_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const AppUser owner = AppUser(role: UserRole.owner, id: 'owner-1', name: 'Fredy');
  final DateTime loginTime = DateTime.utc(2026, 12, 15, 10);

  test('la session expire après 7 jours', () {
    expect(AppConstants.sessionTimeout, const Duration(days: 7));

    final AuthSession session = AuthSession(
      user: owner,
      expiresAt: loginTime.add(AppConstants.sessionTimeout),
    );

    expect(session.isExpired(loginTime.add(const Duration(days: 6, hours: 23))), isFalse);
    expect(session.isExpired(loginTime.add(const Duration(days: 7))), isTrue);
    expect(session.isExpired(loginTime.add(const Duration(days: 8))), isTrue);
  });

  test('la session conserve identité, rôle et échéance', () {
    final AuthSession session = AuthSession(
      user: owner,
      expiresAt: loginTime.add(const Duration(days: 7)),
    );

    final AuthSession? restored = AuthSession.fromMap(session.toMap());

    expect(restored, isNotNull);
    expect(restored!.user.id, 'owner-1');
    expect(restored.user.name, 'Fredy');
    expect(restored.user.role, UserRole.owner);
    expect(restored.expiresAt, session.expiresAt);
    expect(AuthSession.fromMap(<String, dynamic>{'role': 'owner'}), isNull);
    expect(AuthSession.fromMap(<String, dynamic>{'role': 'inconnu', 'expires_at': '2026-12-22T10:00:00Z'}), isNull);
  });

  test('le stockage sécurisé restaure puis efface une session expirée', () async {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
    final SecureSessionService service = SecureSessionService();

    final AuthSession saved = await service.saveSession(
      user: owner,
      duration: AppConstants.sessionTimeout,
      now: loginTime,
    );
    expect(saved.expiresAt, loginTime.add(const Duration(days: 7)));

    final AuthSession? beforeExpiry = await service.restore(
      now: loginTime.add(const Duration(days: 6)),
    );
    expect(beforeExpiry?.user.name, 'Fredy');
    expect(beforeExpiry?.user.role, UserRole.owner);

    final AuthSession? afterExpiry = await service.restore(
      now: loginTime.add(const Duration(days: 7)),
    );
    expect(afterExpiry, isNull);
    expect(await service.restore(now: loginTime), isNull);
  });
}
