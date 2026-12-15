import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/date_utils.dart';
import '../../data/models/company_settings.dart';
import '../../data/models/enums.dart';
import '../../data/models/material.dart';
import '../../data/models/rental_document.dart';
import '../../data/services/stock_service.dart';
import '../../providers/app_providers.dart';
import '../../widgets/animated_count.dart';
import '../../widgets/page_frame.dart';
import '../../widgets/section_card.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/stock_bar.dart';
import '../shell/app_shell.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppPalette palette = context.palette;
    final CompanySettings settings = ref.watch(settingsProvider);
    final AuthState auth = ref.watch(authProvider);
    final AlertsData alerts = ref.watch(alertsProvider);
    final List<RentalDocument> open = ref.watch(openLocationsProvider);
    final List<RentalDocument> returnsToday = ref.watch(todayReturnsProvider);
    final int outstanding = ref.watch(totalOutstandingProvider);
    final List<RentalMaterial> materials = ref.watch(materialsProvider);
    final Map<String, StockLevel> levels = ref.watch(stockLevelsProvider);
    final List<RentalDocument> documents = ref.watch(documentsProvider);
    final List<RentalDocument> withWarnings = ref
        .watch(allDocumentsProvider)
        .where(
          (RentalDocument document) =>
              !document.isDeleted && document.hasStockWarning,
        )
        .toList();

    final UserRole role = auth.user?.role ?? UserRole.owner;
    final String name = auth.user?.resolveDisplayName(settings) ??
        (role.isOwner ? settings.ownerDisplayName : settings.employeeDisplayName);
    final bool completelyEmpty = materials.isEmpty && documents.isEmpty;
    final bool noDocuments = documents.isEmpty;

    final Widget header = _HomeHeader(name: name, role: role);

    final Widget primary = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (noDocuments) ...<Widget>[
          SectionCard(
            title: 'Votre première location',
            subtitle:
                'Vos matériels sont prêts. Créez une facture pour démarrer le suivi.',
            leading: _RoundIcon(
              icon: Icons.north_east_rounded,
              background: palette.primaryTint,
              color: palette.onPrimaryTint,
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: () => showNewDocumentSheet(context),
                icon: const Icon(Icons.add_rounded, size: 20),
                label: const Text('Créer une location'),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (withWarnings.isNotEmpty) ...<Widget>[
          _StockWarningCard(count: withWarnings.length),
          const SizedBox(height: 12),
        ],
        _AlertCards(
          lateCount: alerts.lateCount,
          day21Count: alerts.day21Count,
          onLate: () => context.go('${AppRoutes.alerts}?tab=late'),
          onDay21: () => context.go('${AppRoutes.alerts}?tab=day21'),
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(
              child: _StatCard(
                label: 'Locations en cours',
                value: '${open.length}',
                icon: Icons.receipt_long_rounded,
                onTap: () => context.go(AppRoutes.locations),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatCard(
                label: "Retours aujourd'hui",
                value: '${returnsToday.length}',
                icon: Icons.keyboard_return_rounded,
                onTap: () => context.go('${AppRoutes.alerts}?tab=late'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _RecoverCard(amount: outstanding),
      ],
    );

    final Widget stock = _StockCard(
      materials: materials,
      levels: levels,
      isOwner: role.isOwner,
    );

    final Widget onboarding = Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: _OnboardingCard(isOwner: role.isOwner),
      ),
    );

    return PageFrame(
      maxWidth: 1180,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final bool twoColumns = constraints.maxWidth >= 900;
          final List<Widget> children;

          if (completelyEmpty) {
            children = <Widget>[
              header,
              const SizedBox(height: 18),
              onboarding,
            ];
          } else if (twoColumns) {
            children = <Widget>[
              header,
              const SizedBox(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(flex: 7, child: primary),
                  const SizedBox(width: 16),
                  Expanded(flex: 5, child: stock),
                ],
              ),
            ];
          } else {
            children = <Widget>[
              header,
              const SizedBox(height: 18),
              primary,
              const SizedBox(height: 12),
              stock,
            ];
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 116),
            children: children,
          );
        },
      ),
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({required this.name, required this.role});

  final String name;
  final UserRole role;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Bonjour, $name',
                style: context.texts.headlineMedium?.copyWith(
                  fontSize: 25,
                  color: palette.text,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                AppDate.long(DateTime.now()),
                style: context.texts.bodySmall?.copyWith(
                  color: palette.muted,
                  fontSize: 12.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        StatusChip(
          label: role.isOwner ? 'Propriétaire' : 'Employé',
          tone: AppChipTone.primary,
          icon: role.isOwner
              ? Icons.workspace_premium_outlined
              : Icons.badge_outlined,
        ),
      ],
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({
    required this.icon,
    required this.background,
    required this.color,
    this.size = 42,
  });

  final IconData icon;
  final Color background;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(icon, color: color, size: size * 0.48),
    );
  }
}

class _AlertCards extends StatelessWidget {
  const _AlertCards({
    required this.lateCount,
    required this.day21Count,
    required this.onLate,
    required this.onDay21,
  });

  final int lateCount;
  final int day21Count;
  final VoidCallback onLate;
  final VoidCallback onDay21;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: _BigAlertCard(
            count: lateCount,
            label: 'Retards',
            hint: 'À relancer',
            color: AppColors.red,
            icon: Icons.schedule_rounded,
            onTap: onLate,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _BigAlertCard(
            count: day21Count,
            label: '21e jour',
            hint: 'Dalle + 21 jours',
            color: AppColors.amber,
            icon: Icons.event_repeat_rounded,
            onTap: onDay21,
          ),
        ),
      ],
    );
  }
}

class _BigAlertCard extends StatelessWidget {
  const _BigAlertCard({
    required this.count,
    required this.label,
    required this.hint,
    required this.color,
    required this.icon,
    required this.onTap,
  });

  final int count;
  final String label;
  final String hint;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final bool active = count > 0;
    final Color background = active ? color : palette.surface;
    final Color foreground = active ? Colors.white : palette.text;
    final Color subtle =
        active ? Colors.white.withOpacity(0.78) : palette.muted;

    return Material(
      color: background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: active ? BorderSide.none : BorderSide(color: palette.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        container: true,
        button: true,
        label: '$label : $count. $hint',
        onTap: onTap,
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: 112,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SizedBox(
                  height: 22,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      if (active)
                        Icon(
                          icon,
                          color: Colors.white.withOpacity(0.9),
                          size: 20,
                        )
                      else
                        Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: color.withOpacity(0.11),
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Icon(icon, color: color, size: 14),
                        ),
                      Icon(
                        active
                            ? Icons.arrow_forward_rounded
                            : Icons.check_circle_outline_rounded,
                        color: active
                            ? Colors.white.withOpacity(0.85)
                            : palette.primary,
                        size: 18,
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                AnimatedCount(
                  value: count,
                  style: context.texts.displaySmall?.copyWith(
                    color: foreground,
                    fontSize: 32,
                    height: 1,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  label,
                  style: context.texts.labelLarge?.copyWith(
                    color: foreground,
                    fontSize: 14,
                  ),
                ),
                Text(
                  hint,
                  style: context.texts.bodySmall?.copyWith(
                    color: subtle,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return SectionCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, size: 18, color: palette.muted),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: context.texts.bodySmall?.copyWith(
                    color: palette.muted,
                    fontSize: 12,
                  ),
                  maxLines: 2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: context.texts.headlineLarge?.copyWith(
              fontSize: 27,
              height: 1,
            ),
          ),
        ],
      ),
    );
  }
}

class _RecoverCard extends StatelessWidget {
  const _RecoverCard({required this.amount});

  final int amount;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return SectionCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: <Widget>[
          _RoundIcon(
            icon: Icons.payments_outlined,
            background: palette.primaryTint,
            color: palette.onPrimaryTint,
            size: 46,
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'À récupérer',
                  style: context.texts.bodySmall?.copyWith(
                    color: palette.muted,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: AnimatedCount(
                    value: amount,
                    currency: true,
                    style: context.texts.headlineLarge?.copyWith(
                      fontSize: 27,
                      color: palette.primaryDeep,
                    ),
                  ),
                ),
                Text(
                  'Restes à payer des locations en cours',
                  style: context.texts.bodySmall?.copyWith(
                    color: palette.muted,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StockWarningCard extends StatelessWidget {
  const _StockWarningCard({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.warningTint,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.warning.withOpacity(0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            Icons.inventory_2_outlined,
            color: palette.onWarningTint,
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '$count facture${count > 1 ? 's' : ''} : stock à vérifier',
                  style: context.texts.titleSmall?.copyWith(
                    color: palette.onWarningTint,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Un conflit hors ligne a été détecté. Vérifiez les mouvements de stock.',
                  style: context.texts.bodySmall?.copyWith(
                    color: palette.onWarningTint,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StockCard extends StatelessWidget {
  const _StockCard({
    required this.materials,
    required this.levels,
    required this.isOwner,
  });

  final List<RentalMaterial> materials;
  final Map<String, StockLevel> levels;
  final bool isOwner;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final List<RentalMaterial> shown = materials.take(5).toList();

    return SectionCard(
      title: 'Stock disponible',
      subtitle: materials.isEmpty
          ? null
          : '${materials.length} matériel${materials.length > 1 ? 's' : ''} suivi${materials.length > 1 ? 's' : ''}',
      trailing: materials.isEmpty
          ? null
          : TextButton(
              onPressed: () => context.go(AppRoutes.materials),
              child: const Text('Voir tout'),
            ),
      child: materials.isEmpty
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'Aucun matériel enregistré pour le moment.',
                  style: context.texts.bodyMedium?.copyWith(
                    color: palette.muted,
                  ),
                ),
                if (isOwner) ...<Widget>[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => context.go(AppRoutes.materials),
                    icon: const Icon(Icons.add_rounded, size: 19),
                    label: const Text('Ajouter un matériel'),
                  ),
                ],
              ],
            )
          : Column(
              children: <Widget>[
                for (int i = 0; i < shown.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(height: 13),
                  _StockRow(
                    material: shown[i],
                    level: levels[shown[i].id] ??
                        StockLevel(
                          materialId: shown[i].id,
                          total: shown[i].totalQuantity,
                          sold: 0,
                          rented: 0,
                        ),
                  ),
                ],
                if (materials.length > shown.length) ...<Widget>[
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '+ ${materials.length - shown.length} autre'
                      '${materials.length - shown.length > 1 ? 's' : ''}',
                      style: context.texts.bodySmall?.copyWith(
                        color: palette.muted,
                      ),
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

class _StockRow extends StatelessWidget {
  const _StockRow({required this.material, required this.level});

  final RentalMaterial material;
  final StockLevel level;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                material.name,
                style: context.texts.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${level.available} / ${level.total}',
              style: context.texts.bodySmall?.copyWith(
                color: level.isOut
                    ? palette.danger
                    : level.isLow
                        ? palette.warning
                        : palette.muted,
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        StockBar(level: level),
      ],
    );
  }
}

class _OnboardingCard extends StatelessWidget {
  const _OnboardingCard({required this.isOwner});

  final bool isOwner;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return SectionCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              _RoundIcon(
                icon: Icons.waving_hand_rounded,
                background: palette.warningTint,
                color: palette.onWarningTint,
                size: 44,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Bien démarrer',
                      style: context.texts.titleLarge,
                    ),
                    Text(
                      'Trois étapes, une seule saisie.',
                      style: context.texts.bodySmall?.copyWith(
                        color: palette.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const _Step(
            number: '1',
            title: 'Ajoutez vos matériels',
            subtitle:
                'Chandelles, planches, tirants, brouettes… avec leur quantité.',
          ),
          const SizedBox(height: 13),
          const _Step(
            number: '2',
            title: 'Créez une location',
            subtitle:
                'Le stock se met à jour tout seul et la facture est prête à imprimer.',
          ),
          const SizedBox(height: 13),
          const _Step(
            number: '3',
            title: 'Suivez les retours',
            subtitle:
                'Alertes de retard et du 21e jour, calculées sans internet.',
          ),
          const SizedBox(height: 20),
          if (isOwner) ...<Widget>[
            FilledButton.icon(
              onPressed: () => context.go(AppRoutes.materials),
              icon: const Icon(Icons.inventory_2_outlined, size: 20),
              label: const Text('Ajouter mes matériels'),
            ),
            const SizedBox(height: 9),
          ],
          OutlinedButton.icon(
            onPressed: () => showNewDocumentSheet(context),
            icon: const Icon(Icons.add_rounded, size: 20),
            label: const Text('Créer une location ou un devis'),
          ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.number,
    required this.title,
    required this.subtitle,
  });

  final String number;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: palette.primaryTint,
            borderRadius: BorderRadius.circular(9),
          ),
          alignment: Alignment.center,
          child: Text(
            number,
            style: context.texts.labelMedium?.copyWith(
              color: palette.onPrimaryTint,
              fontSize: 12.5,
            ),
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(title, style: context.texts.titleSmall),
              const SizedBox(height: 1),
              Text(
                subtitle,
                style: context.texts.bodySmall?.copyWith(
                  color: palette.muted,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
