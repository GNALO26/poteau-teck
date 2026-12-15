import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/modal_visibility.dart';
import '../../data/models/company_settings.dart';
import '../../data/models/enums.dart';
import '../../providers/app_providers.dart';
import '../../widgets/app_dialogs.dart';
import '../../widgets/app_sheet.dart';
import '../../widgets/brand_mark.dart';
import '../../widgets/status_chip.dart';

/// Coquille commune : AppBar, menu hamburger et bouton « + ».
class AppShell extends ConsumerWidget {
  const AppShell({
    super.key,
    required this.location,
    required this.child,
  });

  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AlertsData alerts = ref.watch(alertsProvider);
    final CompanySettings settings = ref.watch(settingsProvider);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool wide = constraints.maxWidth >= 1024;
        final AppBar appBar = _buildAppBar(
          context,
          alerts: alerts,
          wide: wide,
          settings: settings,
        );
        final Widget fab = _buildFab(context, wide: wide);

        if (wide) {
          return Scaffold(
            appBar: appBar,
            drawer: const _AppDrawer(),
            floatingActionButton: fab,
            body: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const SizedBox(width: 272, child: _Sidebar()),
                Container(width: 1, color: context.palette.lineSoft),
                Expanded(child: SyncLifecycle(child: child)),
              ],
            ),
          );
        }

        return Scaffold(
          appBar: appBar,
          drawer: const _AppDrawer(),
          floatingActionButton: fab,
          body: SyncLifecycle(child: child),
        );
      },
    );
  }

  AppBar _buildAppBar(
    BuildContext context, {
    required AlertsData alerts,
    required bool wide,
    required CompanySettings settings,
  }) {
    return AppBar(
      leading: wide
          ? Padding(
              padding: const EdgeInsets.only(left: 16),
              child: Row(
                children: <Widget>[
                  const BrandMark(size: 30, withShadow: false),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      settings.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.texts.labelMedium?.copyWith(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: context.palette.primaryDeep,
                        height: 1.15,
                      ),
                    ),
                  ),
                ],
              ),
            )
          : Builder(
              builder: (BuildContext context) {
                return IconButton(
                  onPressed: () => Scaffold.of(context).openDrawer(),
                  icon: const Icon(Icons.menu_rounded),
                  tooltip: 'Menu',
                );
              },
            ),
      leadingWidth: wide ? 256 : null,
      titleSpacing: wide ? 32 : 2,
      title: Row(
        children: <Widget>[
          if (!wide && location == AppRoutes.home) ...<Widget>[
            const BrandMark(size: 28, withShadow: false),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Text(
              _titleFor(location, wide: wide),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      actions: <Widget>[
        if (wide)
          Builder(
            builder: (BuildContext context) {
              return IconButton(
                onPressed: () => Scaffold.of(context).openDrawer(),
                icon: const Icon(Icons.menu_open_rounded),
                tooltip: 'Navigation',
              );
            },
          ),
        _AlertBell(
          count: alerts.activeCount,
          onTap: () => context.go(AppRoutes.alerts),
        ),
        const SizedBox(width: 6),
      ],
    );
  }

  Widget _buildFab(BuildContext context, {required bool wide}) {
    return ValueListenableBuilder<int>(
      valueListenable: appModalDepth,
      builder: (BuildContext context, int depth, Widget? _) {
        if (depth > 0) return const SizedBox.shrink();
        if (wide) {
          return FloatingActionButton.extended(
            onPressed: () => showNewDocumentSheet(context),
            tooltip: 'Nouvelle location ou devis',
            icon: const Icon(Icons.add_rounded, size: 22),
            label: const Text('Nouveau document'),
          );
        }
        return FloatingActionButton(
          onPressed: () => showNewDocumentSheet(context),
          tooltip: 'Nouvelle location ou devis',
          child: const Icon(Icons.add_rounded, size: 30),
        );
      },
    );
  }

  String _titleFor(String path, {bool wide = false}) {
    switch (path) {
      case AppRoutes.home:
        return wide ? 'Tableau de bord' : 'Poteau Teck';
      case AppRoutes.locations:
        return 'Locations';
      case AppRoutes.quotes:
        return 'Devis';
      case AppRoutes.materials:
        return 'Matériels';
      case AppRoutes.clients:
        return 'Clients';
      case AppRoutes.notes:
        return 'Notes';
      case AppRoutes.alerts:
        return 'Alertes';
      case AppRoutes.bilans:
        return 'Bilans';
      case AppRoutes.settings:
        return 'Paramètres';
      default:
        return 'Poteau Teck';
    }
  }
}

class _AlertBell extends StatelessWidget {
  const _AlertBell({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        IconButton(
          onPressed: onTap,
          icon: const Icon(Icons.notifications_none_rounded),
          tooltip: 'Alertes',
        ),
        if (count > 0)
          Positioned(
            right: 4,
            top: 5,
            child: IgnorePointer(
              child: Container(
                constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: palette.danger,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: palette.surface, width: 1.5),
                ),
                alignment: Alignment.center,
                child: Text(
                  count > 9 ? '9+' : '$count',
                  style: context.texts.labelSmall?.copyWith(
                    color: Colors.white,
                    fontSize: 9,
                    height: 1.1,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _AppDrawer extends StatelessWidget {
  const _AppDrawer();

  @override
  Widget build(BuildContext context) {
    return const Drawer(child: _NavigationPanel(inDrawer: true));
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.palette.surface,
      child: const _NavigationPanel(
        inDrawer: false,
        showBrand: false,
      ),
    );
  }
}

class _NavigationPanel extends ConsumerWidget {
  const _NavigationPanel({
    required this.inDrawer,
    this.showBrand = true,
  });

  final bool inDrawer;
  final bool showBrand;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppPalette palette = context.palette;
    final CompanySettings settings = ref.watch(settingsProvider);
    final AuthState auth = ref.watch(authProvider);
    final UserRole role = auth.user?.role ?? UserRole.employee;
    final String displayName = auth.user?.resolveDisplayName(settings) ??
        (role.isOwner ? settings.ownerDisplayName : settings.employeeDisplayName);
    final String location = GoRouterState.of(context).uri.path;

    final List<_DrawerEntry> entries = <_DrawerEntry>[
      const _DrawerEntry(
        icon: Icons.home_outlined,
        selectedIcon: Icons.home_rounded,
        label: 'Accueil',
        path: AppRoutes.home,
      ),
      const _DrawerEntry(
        icon: Icons.receipt_long_outlined,
        selectedIcon: Icons.receipt_long_rounded,
        label: 'Locations',
        path: AppRoutes.locations,
      ),
      const _DrawerEntry(
        icon: Icons.request_quote_outlined,
        selectedIcon: Icons.request_quote_rounded,
        label: 'Devis',
        path: AppRoutes.quotes,
      ),
      const _DrawerEntry(
        icon: Icons.inventory_2_outlined,
        selectedIcon: Icons.inventory_2_rounded,
        label: 'Matériels',
        path: AppRoutes.materials,
      ),
      const _DrawerEntry(
        icon: Icons.people_alt_outlined,
        selectedIcon: Icons.people_alt_rounded,
        label: 'Clients',
        path: AppRoutes.clients,
      ),
      const _DrawerEntry(
        icon: Icons.sticky_note_2_outlined,
        selectedIcon: Icons.sticky_note_2_rounded,
        label: 'Notes',
        path: AppRoutes.notes,
      ),
      if (role.isOwner)
        const _DrawerEntry(
          icon: Icons.insights_outlined,
          selectedIcon: Icons.insights_rounded,
          label: 'Bilans',
          path: AppRoutes.bilans,
        ),
      if (role.isOwner)
        const _DrawerEntry(
          icon: Icons.settings_outlined,
          selectedIcon: Icons.settings_rounded,
          label: 'Paramètres',
          path: AppRoutes.settings,
        ),
    ];

    return SafeArea(
      child: Column(
        children: <Widget>[
          if (showBrand)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
              child: Row(
                children: <Widget>[
                  const BrandMark(size: 46),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          settings.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.texts.titleMedium?.copyWith(
                            fontSize: 16,
                            color: palette.primaryDeep,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Location de matériels',
                          style: context.texts.bodySmall?.copyWith(
                            color: palette.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          Container(
            margin: EdgeInsets.fromLTRB(16, showBrand ? 0 : 16, 16, 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: palette.surfaceAlt,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: palette.lineSoft),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: palette.primaryTint,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    role.initial,
                    style: context.texts.titleMedium?.copyWith(
                      color: palette.onPrimaryTint,
                      fontSize: 16,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        displayName,
                        style: context.texts.titleSmall?.copyWith(fontSize: 14),
                      ),
                      const SizedBox(height: 3),
                      StatusChip(
                        label: role.label,
                        tone: AppChipTone.primary,
                        dense: true,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Divider(height: 1, color: palette.lineSoft),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              children: <Widget>[
                for (final _DrawerEntry entry in entries)
                  _DrawerItem(
                    entry: entry,
                    selected: location == entry.path,
                    onTap: () {
                      final GoRouter router = GoRouter.of(context);
                      if (inDrawer) Navigator.of(context).pop();
                      router.go(entry.path);
                    },
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: palette.primaryTint,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    Icons.cloud_off_rounded,
                    size: 16,
                    color: palette.onPrimaryTint,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Fonctionne sans internet. Les données restent sur cet appareil.',
                      style: context.texts.bodySmall?.copyWith(
                        color: palette.onPrimaryTint,
                        fontSize: 11.5,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: TextButton.icon(
              onPressed: () async {
                final GoRouter router = GoRouter.of(context);
                final bool confirmed = await showConfirmDialog(
                  context,
                  title: 'Se déconnecter ?',
                  message:
                      'Votre code d\'accès sera demandé à la prochaine ouverture.',
                  confirmLabel: 'Se déconnecter',
                  danger: true,
                  icon: Icons.logout_rounded,
                );
                if (!confirmed || !context.mounted) return;
                if (inDrawer) Navigator.of(context).pop();
                ref.read(authProvider.notifier).logout();
                router.go(AppRoutes.login);
              },
              icon: const Icon(Icons.logout_rounded, size: 19),
              label: const Text('Se déconnecter'),
              style: TextButton.styleFrom(
                foregroundColor: palette.danger,
                minimumSize: const Size.fromHeight(46),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DrawerEntry {
  const _DrawerEntry({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.path,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final String path;
}

class _DrawerItem extends StatelessWidget {
  const _DrawerItem({
    required this.entry,
    required this.selected,
    required this.onTap,
  });

  final _DrawerEntry entry;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: entry.label,
      onTap: onTap,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 1.5),
        child: Material(
          color: selected ? palette.primaryTint : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: <Widget>[
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 3,
                    height: 22,
                    decoration: BoxDecoration(
                      color:
                          selected ? palette.primaryDeep : Colors.transparent,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Icon(
                    selected ? entry.selectedIcon : entry.icon,
                    size: 21,
                    color: selected ? palette.onPrimaryTint : palette.muted,
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Text(
                      entry.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.texts.bodyLarge?.copyWith(
                        fontSize: 14.5,
                        fontWeight:
                            selected ? FontWeight.w800 : FontWeight.w600,
                        color: selected ? palette.onPrimaryTint : palette.text,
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

/// Choix du type de document, depuis le bouton « + ».
Future<void> showNewDocumentSheet(BuildContext context) async {
  final DocumentType? type = await showAppSheet<DocumentType>(
    context,
    title: 'Nouveau document',
    subtitle: 'Que souhaitez-vous créer ?',
    child: Column(
      children: <Widget>[
        _NewDocumentTile(
          icon: Icons.receipt_long_rounded,
          title: 'Nouvelle location',
          subtitle: 'Facture et sortie de stock',
          type: DocumentType.invoice,
        ),
        const SizedBox(height: 10),
        _NewDocumentTile(
          icon: Icons.request_quote_rounded,
          title: 'Nouveau devis',
          subtitle: 'Proposition sans effet sur le stock',
          type: DocumentType.quote,
        ),
        const SizedBox(height: 14),
        Text(
          'Les deux utilisent le même modèle de document. '
          'Un devis peut être transformé en facture en un geste.',
          textAlign: TextAlign.center,
          style: context.texts.bodySmall?.copyWith(
            color: context.palette.muted,
            height: 1.45,
          ),
        ),
      ],
    ),
  );

  if (type != null && context.mounted) {
    context.push('${AppRoutes.newDocument}?type=${type.queryValue}');
  }
}

class _NewDocumentTile extends StatelessWidget {
  const _NewDocumentTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.type,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final DocumentType type;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Semantics(
      container: true,
      button: true,
      label: '$title. $subtitle',
      onTap: () => Navigator.of(context).pop(type),
      excludeSemantics: true,
      child: Material(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: () => Navigator.of(context).pop(type),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: <Widget>[
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: palette.primary,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    icon,
                    color: Theme.of(context).colorScheme.onPrimary,
                    size: 23,
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(title, style: context.texts.titleMedium),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: context.texts.bodySmall?.copyWith(
                          color: palette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 15,
                  color: palette.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
