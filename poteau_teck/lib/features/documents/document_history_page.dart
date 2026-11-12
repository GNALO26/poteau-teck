import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/date_utils.dart';
import '../../data/models/audit_entry.dart';
import '../../data/models/enums.dart';
import '../../data/models/rental_document.dart';
import '../../providers/app_providers.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/page_frame.dart';
import '../../widgets/section_card.dart';
import '../../widgets/status_chip.dart';

class DocumentHistoryPage extends ConsumerWidget {
  const DocumentHistoryPage({super.key, required this.documentId});

  final String documentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AuthState auth = ref.watch(authProvider);
    final bool isOwner = auth.user?.isOwner ?? false;
    final RentalDocument? document =
        ref.watch(documentByIdProvider(documentId));

    if (!isOwner) {
      return Scaffold(
        appBar: AppBar(title: const Text('Historique')),
        body: const EmptyState(
          icon: Icons.lock_outline_rounded,
          title: 'Accès réservé',
          message:
              'Seul le propriétaire peut consulter le journal des modifications.',
        ),
      );
    }

    final AsyncValue<List<AuditEntry>> entriesAsync =
        ref.watch(auditForDocumentProvider(documentId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Historique'),
        actions: <Widget>[
          if (document != null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: StatusChip(
                  label: document.number,
                  tone: AppChipTone.primary,
                  dense: true,
                ),
              ),
            ),
        ],
      ),
      body: PageFrame(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: <Widget>[
            if (document != null)
              SectionCard(
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            document.clientDisplayName,
                            style: context.texts.titleMedium,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${document.type.label} · ${document.number} · '
                            'créée par ${document.createdBy}',
                            style: context.texts.bodySmall?.copyWith(
                              color: context.palette.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            entriesAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (_, __) => SectionCard(
                child: EmptyState(
                  icon: Icons.error_outline_rounded,
                  title: 'Lecture impossible',
                  message: 'Le journal n\'a pas pu être chargé.',
                  compact: true,
                ),
              ),
              data: (List<AuditEntry> entries) {
                if (entries.isEmpty) {
                  return SectionCard(
                    child: EmptyState(
                      icon: Icons.history_rounded,
                      title: 'Aucune modification',
                      message: 'La création, les paiements, les retours et les '
                          'modifications apparaîtront ici.',
                      compact: true,
                    ),
                  );
                }

                return Column(
                  children: <Widget>[
                    for (int i = 0; i < entries.length; i++) ...<Widget>[
                      _AuditTile(entry: entries[i]),
                      if (i < entries.length - 1) const SizedBox(height: 8),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _AuditTile extends StatelessWidget {
  const _AuditTile({required this.entry});

  final AuditEntry entry;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final bool hasOld = (entry.oldValue ?? '').trim().isNotEmpty;
    final bool hasNew = (entry.newValue ?? '').trim().isNotEmpty;

    IconData icon;
    switch (entry.field) {
      case 'Création':
        icon = Icons.add_circle_outline_rounded;
      case 'Paiement':
        icon = Icons.payments_outlined;
      case 'Retour':
        icon = Icons.assignment_return_outlined;
      case 'Fermeture':
        icon = Icons.lock_outline_rounded;
      case 'Transformation':
        icon = Icons.swap_horiz_rounded;
      case 'Suppression':
        icon = Icons.delete_outline_rounded;
      default:
        icon = Icons.edit_outlined;
    }

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: palette.primaryTint,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 18, color: palette.onPrimaryTint),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        entry.field,
                        style: context.texts.titleSmall?.copyWith(fontSize: 13),
                      ),
                    ),
                    Text(
                      AppDate.dateTime(entry.at),
                      style: context.texts.bodySmall?.copyWith(
                        color: palette.muted,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
                if (hasOld || hasNew) ...<Widget>[
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: palette.surfaceAlt,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: <Widget>[
                        if (hasOld)
                          Text(
                            entry.oldValue!,
                            style: context.texts.bodySmall?.copyWith(
                              color: palette.muted,
                              fontSize: 11.5,
                              decoration:
                                  hasNew ? TextDecoration.lineThrough : null,
                            ),
                          ),
                        if (hasOld && hasNew)
                          Icon(
                            Icons.arrow_forward_rounded,
                            size: 13,
                            color: palette.muted,
                          ),
                        if (hasNew)
                          Text(
                            entry.newValue!,
                            style: context.texts.bodySmall?.copyWith(
                              color: palette.text,
                              fontWeight: FontWeight.w700,
                              fontSize: 11.5,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 5),
                Text(
                  entry.userName.trim().isEmpty
                      ? 'Utilisateur inconnu'
                      : 'Par ${entry.userName}',
                  style: context.texts.bodySmall?.copyWith(
                    color: palette.muted,
                    fontSize: 10.5,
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
