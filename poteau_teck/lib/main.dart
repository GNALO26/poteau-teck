import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app.dart';
import 'core/theme/app_theme.dart';
import 'data/services/storage_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Garde l'URL du navigateur synchronisée avec les pages poussées
  // (formulaire, détail, PDF). Sur mobile, cela ne change rien.
  GoRouter.optionURLReflectsImperativeAPIs = true;

  try {
    await initializeDateFormatting('fr_FR', null);
    await StorageService.init();
  } catch (error, stack) {
    debugPrint('Initialisation impossible : $error');
    debugPrintStack(stackTrace: stack);
    runApp(_StartupErrorApp(error: '$error'));
    return;
  }

  runApp(const ProviderScope(child: PoteauTeckApp()));
}

class _StartupErrorApp extends StatelessWidget {
  const _StartupErrorApp({required this.error});

  final String error;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      locale: const Locale('fr', 'FR'),
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(
                    Icons.error_outline_rounded,
                    size: 52,
                    color: Colors.red,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'L\'application n\'a pas pu démarrer',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Les données locales n\'ont pas pu être ouvertes. '
                    'Fermez l\'application puis réessayez.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontFamily: 'Manrope', fontSize: 14),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFBE3E1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      error,
                      style: const TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 11,
                        color: Color(0xFF7F1D1A),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
