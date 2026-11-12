import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/result.dart';
import '../../data/models/document_line.dart';
import '../../data/models/material.dart';
import '../../data/models/rental_document.dart';
import '../../data/services/stock_service.dart';
import '../../providers/app_providers.dart';
import '../../widgets/adaptive_grid.dart';
import '../../widgets/app_dialogs.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/page_frame.dart';
import '../../widgets/section_card.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/stock_bar.dart';
import 'widgets/material_form_sheet.dart';

class MaterialsPage extends ConsumerStatefulWidget {
  const MaterialsPage({super.key});

  @override
  ConsumerState<MaterialsPage> createState() => _MaterialsPageState();
}

class _MaterialsPageState extends ConsumerState<MaterialsPage> {
  final TextEditingController _search = TextEditingController();
  bool _showArchived = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final AuthState auth = ref.watch(authProvider);
    final bool isOwner = auth.user?.isOwner ?? false;
    final List<RentalMaterial> materials = ref.watch(materialsProvider);
    final List<RentalMaterial> archived = ref.watch(archivedMaterialsProvider);
    final Map<String, StockLevel> levels = ref.watch(stockLevelsProvider);

    final String query = _search.text.trim().toLowerCase();
    final List<RentalMaterial> visible = materials.where((RentalMaterial item) {
      return query.isEmpty ||
          item.name.toLowerCase().contains(query) ||
          (item.detail ?? '').toLowerCase().contains(query);
    }).toList();

    int totalPieces = 0;
    int availablePieces = 0;
    for (final RentalMaterial material in materials) {
      totalPieces += material.totalQuantity;
      availablePieces += levels[material.id]?.available ?? 0;
    }

    return PageFrame(
      maxWidth: 1180,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: palette.primaryTint,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  Icons.inventory_2_outlined,
                  size: 22,
                  color: palette.onPrimaryTint,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '${materials.length} matériel${materials.length > 1 ? 's' : ''} · '
                        '$totalPieces pièce${totalPieces > 1 ? 's' : ''}',
                        style: context.texts.titleSmall?.copyWith(
                          color: palette.onPrimaryTint,
                        ),
                      ),
                      Text(
                        '$availablePieces disponible${availablePieces > 1 ? 's' : ''} au total',
                        style: context.texts.bodySmall?.copyWith(
                          color: palette.onPrimaryTint.withOpacity(0.85),
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isOwner)
                  IconButton(
                    onPressed: () => _openForm(),
                    icon: const Icon(Icons.add_circle_outline_rounded),
                    color: palette.onPrimaryTint,
                    tooltip: 'Ajouter un matériel',
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: 'Rechercher un matériel…',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
          if (!isOwner) ...<Widget>[
            const SizedBox(height: 10),
            const _ReadOnlyNotice(),
          ],
          if (archived.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(() => _showArchived = !_showArchived),
                icon: Icon(
                  _showArchived
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 17,
                ),
                label: Text(
                  _showArchived
                      ? 'Masquer les retirés'
                      : 'Afficher les retirés (${archived.length})',
                ),
              ),
            ),
          ],
          const SizedBox(height: 6),
          if (materials.isEmpty)
            SectionCard(
              child: EmptyState(
                icon: Icons.inventory_2_outlined,
                title: 'Aucun matériel',
                message: isOwner
                    ? 'Ajoutez vos chandelles, planches, tirants et brouettes pour démarrer.'
                    : 'Le propriétaire n\'a pas encore ajouté de matériel.',
                actionLabel: isOwner ? 'Ajouter un matériel' : null,
                onAction: isOwner ? () => _openForm() : null,
              ),
            )
          else if (visible.isEmpty)
            SectionCard(
              child: EmptyState(
                icon: Icons.search_off_rounded,
                title: 'Aucun résultat',
                message: 'Aucun matériel ne correspond à cette recherche.',
                compact: true,
              ),
            )
          else
            AdaptiveGrid(
              minItemWidth: 370,
              maxColumns: 2,
              children: <Widget>[
                for (final RentalMaterial material in visible)
                  _MaterialCard(
                    material: material,
                    level: levels[material.id] ??
                        StockLevel(
                          materialId: material.id,
                          total: material.totalQuantity,
                          sold: 0,
                          rented: 0,
                        ),
                    isOwner: isOwner,
                    onEdit: () => _openForm(material: material),
                    onArchive: () => _setActive(material, false),
                  ),
              ],
            ),
          if (_showArchived && archived.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Icon(Icons.archive_outlined, size: 16, color: palette.muted),
                const SizedBox(width: 6),
                Text(
                  'Matériaux retirés',
                  style: context.texts.labelMedium?.copyWith(
                    color: palette.muted,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            AdaptiveGrid(
              minItemWidth: 370,
              maxColumns: 2,
              children: <Widget>[
                for (final RentalMaterial material in archived)
                  _MaterialCard(
                    material: material,
                    level: levels[material.id] ??
                        StockLevel(
                          materialId: material.id,
                          total: material.totalQuantity,
                          sold: 0,
                          rented: 0,
                        ),
                    isOwner: isOwner,
                    archived: true,
                    onEdit: () => _openForm(material: material),
                    onArchive: () => _setActive(material, true),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _openForm({RentalMaterial? material}) async {
    final List<RentalDocument> documents = ref.read(allDocumentsProvider);
    int engaged = 0;
    if (material != null) {
      for (final RentalDocument document in documents) {
        if (document.isQuote) continue;
        for (final DocumentLine line in document.lines) {
          if (line.materialId != material.id) continue;
          engaged += line.sold ? line.quantity : line.remainingQuantity;
        }
      }
    }

    final RentalMaterial? draft = await showMaterialFormSheet(context,
        material: material, engaged: engaged);
    if (draft == null || !mounted) return;
    draft.isActive = material?.isActive ?? true;

    final Result<RentalMaterial> result =
        await ref.read(materialServiceProvider).save(
              draft,
              isNew: material == null,
              documents: documents,
            );
    if (!mounted) return;

    switch (result) {
      case Ok<RentalMaterial>():
        showAppSnackBar(
          context,
          material == null ? 'Matériel ajouté.' : 'Matériel modifié.',
          isSuccess: true,
        );
      case Err<RentalMaterial>(:final String message):
        showAppSnackBar(context, message, isError: true);
    }
  }

  Future<void> _setActive(RentalMaterial material, bool active) async {
    final bool confirmed = await showConfirmDialog(
      context,
      title: active ? 'Réactiver ce matériel ?' : 'Retirer ce matériel ?',
      message: active
          ? '${material.name} sera de nouveau proposé dans les nouvelles locations.'
          : '${material.name} ne sera plus proposé dans les nouvelles locations. '
              'L\'historique et les documents existants sont conservés.',
      confirmLabel: active ? 'Réactiver' : 'Retirer',
      danger: !active,
      icon: active ? Icons.restore_rounded : Icons.archive_outlined,
    );
    if (!confirmed || !mounted) return;

    await ref.read(materialServiceProvider).setActive(material, active);
    if (!mounted) return;
    showAppSnackBar(
      context,
      active ? 'Matériel réactivé.' : 'Matériel retiré.',
      isSuccess: true,
    );
  }
}

class _ReadOnlyNotice extends StatelessWidget {
  const _ReadOnlyNotice();

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.lineSoft),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.lock_outline_rounded, size: 16, color: palette.muted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Consultation seule. Seul le propriétaire peut modifier les matériels.',
              style: context.texts.bodySmall?.copyWith(
                color: palette.muted,
                fontSize: 11.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MaterialCard extends StatelessWidget {
  const _MaterialCard({
    required this.material,
    required this.level,
    required this.isOwner,
    required this.onEdit,
    required this.onArchive,
    this.archived = false,
  });

  final RentalMaterial material;
  final StockLevel level;
  final bool isOwner;
  final VoidCallback onEdit;
  final VoidCallback onArchive;
  final bool archived;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return SectionCard(
      onTap: isOwner ? onEdit : null,
      padding: const EdgeInsets.all(14),
      color: archived ? palette.surfaceAlt : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: archived ? palette.lineSoft : palette.primaryTint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.inventory_2_outlined,
                  size: 19,
                  color: archived ? palette.muted : palette.onPrimaryTint,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      material.name,
                      style: context.texts.titleSmall?.copyWith(fontSize: 14),
                    ),
                    if ((material.detail ?? '').trim().isNotEmpty)
                      Text(
                        material.detail!.trim(),
                        style: context.texts.bodySmall?.copyWith(
                          color: palette.muted,
                          fontSize: 11.5,
                        ),
                      ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 5,
                      runSpacing: 4,
                      children: <Widget>[
                        StatusChip(
                          label:
                              archived ? 'Retiré' : '${level.available} dispo',
                          tone: archived
                              ? AppChipTone.outline
                              : level.isOut
                                  ? AppChipTone.danger
                                  : level.isLow
                                      ? AppChipTone.warning
                                      : AppChipTone.success,
                          dense: true,
                        ),
                        if (level.sold > 0)
                          StatusChip(
                            label:
                                '${level.sold} vendu${level.sold > 1 ? 's' : ''}',
                            tone: AppChipTone.neutral,
                            dense: true,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (isOwner)
                PopupMenuButton<bool>(
                  tooltip: 'Actions',
                  onSelected: (bool value) {
                    if (value) {
                      onArchive();
                    } else {
                      onEdit();
                    }
                  },
                  itemBuilder: (BuildContext context) => <PopupMenuEntry<bool>>[
                    const PopupMenuItem<bool>(
                      value: false,
                      child: Text('Modifier'),
                    ),
                    PopupMenuItem<bool>(
                      value: true,
                      child: Text(archived ? 'Réactiver' : 'Retirer'),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 12),
          StockBar(level: level),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Loué : ${level.rented}'
                  '${level.sold > 0 ? ' · Vendu : ${level.sold}' : ''}'
                  ' · Total : ${level.total}',
                  style: context.texts.bodySmall?.copyWith(
                    color: palette.muted,
                    fontSize: 11.5,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
