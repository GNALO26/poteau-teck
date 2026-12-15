import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/constants.dart';
import 'core/theme/app_colors.dart';
import 'data/models/enums.dart';
import 'data/models/rental_document.dart';
import 'features/alerts/alerts_page.dart';
import 'features/auth/login_page.dart';
import 'features/auth/splash_page.dart';
import 'features/bilans/bilans_page.dart';
import 'features/clients/clients_page.dart';
import 'features/documents/document_detail_page.dart';
import 'features/documents/document_form_page.dart';
import 'features/documents/document_history_page.dart';
import 'features/documents/document_pdf_page.dart';
import 'features/documents/document_preview_page.dart';
import 'features/documents/documents_list_page.dart';
import 'features/home/home_page.dart';
import 'features/materials/materials_page.dart';
import 'features/notes/notes_page.dart';
import 'features/settings/access_codes_page.dart';
import 'features/settings/settings_page.dart';
import 'features/shell/app_shell.dart';
import 'providers/auth_provider.dart';

class RouterRefreshStream extends ChangeNotifier {
  RouterRefreshStream(Stream<dynamic> stream) {
    _subscription = stream.asBroadcastStream().listen((_) => notifyListeners());
  }

  late final StreamSubscription<dynamic> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}

final Provider<GoRouter> routerProvider = Provider<GoRouter>((Ref ref) {
  final AuthNotifier auth = ref.watch(authProvider.notifier);
  final RouterRefreshStream refresh = RouterRefreshStream(auth.stream);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: AppRoutes.home,
    refreshListenable: refresh,
    redirect: (BuildContext context, GoRouterState state) {
      final AuthState authState = ref.read(authProvider);
      final String location = state.matchedLocation;

      if (authState.restoring) {
        return location == AppRoutes.splash ? null : AppRoutes.splash;
      }

      final bool loggingIn = location == AppRoutes.login;
      final bool onSplash = location == AppRoutes.splash;

      if (!authState.isAuthenticated) {
        return loggingIn ? null : AppRoutes.login;
      }
      if (loggingIn || onSplash) return AppRoutes.home;

      if (!authState.isOwner) {
        final bool ownerOnly = location == AppRoutes.bilans ||
            location.startsWith(AppRoutes.settings);
        if (ownerOnly) return AppRoutes.home;
      }
      return null;
    },
    errorBuilder: (BuildContext context, GoRouterState state) {
      return Scaffold(
        appBar: AppBar(title: const Text('Page introuvable')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  Icons.explore_off_outlined,
                  size: 46,
                  color: context.palette.muted,
                ),
                const SizedBox(height: 12),
                Text(
                  'Cette page n\'existe pas.',
                  style: context.texts.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: () => context.go(AppRoutes.home),
                  child: const Text('Retour à l\'accueil'),
                ),
              ],
            ),
          ),
        ),
      );
    },
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.splash,
        builder: (BuildContext context, GoRouterState state) =>
            const SplashPage(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (BuildContext context, GoRouterState state) =>
            const LoginPage(),
      ),

      // Le chemin littéral doit précéder /document/:id.
      GoRoute(
        path: AppRoutes.newDocument,
        builder: (BuildContext context, GoRouterState state) {
          final DocumentType type = DocumentTypeX.fromQuery(
            state.uri.queryParameters['type'],
          );
          return DocumentFormPage(initialType: type);
        },
      ),
      GoRoute(
        path: '${AppRoutes.documentDetail}/:id',
        builder: (BuildContext context, GoRouterState state) {
          return DocumentDetailPage(
            documentId: state.pathParameters['id']!,
          );
        },
        routes: <RouteBase>[
          GoRoute(
            path: 'edit',
            builder: (BuildContext context, GoRouterState state) {
              return DocumentFormPage(
                documentId: state.pathParameters['id'],
              );
            },
          ),
          GoRoute(
            path: 'pdf',
            builder: (BuildContext context, GoRouterState state) {
              return DocumentPdfPage(
                documentId: state.pathParameters['id']!,
              );
            },
          ),
          GoRoute(
            path: 'history',
            builder: (BuildContext context, GoRouterState state) {
              return DocumentHistoryPage(
                documentId: state.pathParameters['id']!,
              );
            },
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.preview,
        builder: (BuildContext context, GoRouterState state) {
          return DocumentPreviewPage(
            document: state.extra is RentalDocument
                ? state.extra! as RentalDocument
                : null,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.accessCodes,
        builder: (BuildContext context, GoRouterState state) =>
            const AccessCodesPage(),
      ),

      ShellRoute(
        builder: (
          BuildContext context,
          GoRouterState state,
          Widget child,
        ) {
          return AppShell(location: state.uri.path, child: child);
        },
        routes: <RouteBase>[
          GoRoute(
            path: AppRoutes.home,
            builder: (BuildContext context, GoRouterState state) =>
                const HomePage(),
          ),
          GoRoute(
            path: AppRoutes.locations,
            builder: (BuildContext context, GoRouterState state) =>
                const DocumentsListPage(type: DocumentType.invoice),
          ),
          GoRoute(
            path: AppRoutes.quotes,
            builder: (BuildContext context, GoRouterState state) =>
                const DocumentsListPage(type: DocumentType.quote),
          ),
          GoRoute(
            path: AppRoutes.materials,
            builder: (BuildContext context, GoRouterState state) =>
                const MaterialsPage(),
          ),
          GoRoute(
            path: AppRoutes.clients,
            builder: (BuildContext context, GoRouterState state) =>
                const ClientsPage(),
          ),
          GoRoute(
            path: AppRoutes.notes,
            builder: (BuildContext context, GoRouterState state) =>
                const NotesPage(),
          ),
          GoRoute(
            path: AppRoutes.alerts,
            builder: (BuildContext context, GoRouterState state) => AlertsPage(
              initialTab: state.uri.queryParameters['tab'] ?? 'late',
            ),
          ),
          GoRoute(
            path: AppRoutes.bilans,
            builder: (BuildContext context, GoRouterState state) =>
                const BilansPage(),
          ),
          GoRoute(
            path: AppRoutes.settings,
            builder: (BuildContext context, GoRouterState state) =>
                const SettingsPage(),
          ),
        ],
      ),
    ],
  );
});
