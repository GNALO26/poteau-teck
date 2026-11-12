import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/contact_utils.dart';
import '../../core/utils/date_utils.dart';
import '../../data/models/document_line.dart';
import '../../data/models/rental_document.dart';
import '../../providers/app_providers.dart';
import '../../widgets/adaptive_grid.dart';
import '../../widgets/app_dialogs.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/page_frame.dart';
import '../../widgets/section_card.dart';
import '../../widgets/segmented_control.dart';
import '../../widgets/status_chip.dart';

class AlertsPage extends ConsumerStatefulWidget {
  const AlertsPage({super.key, this.initialTab = 'late'});

  final String initialTab;

  @override
  ConsumerState<AlertsPage> createState() => _AlertsPageState();
}

class _AlertsPageState extends ConsumerState<AlertsPage> {
  late String _tab;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab == 'day21' ? 'day21' : 'late';
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final AlertsData alerts = ref.watch(alertsProvider);
    final bool lateTab = _tab == 'late';
    final List<RentalDocument> documents = lateTab ? alerts.late : alerts.day21;

    return PageFrame(
      maxWidth: 1180,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
        children: <Widget>[
          AppSegmented<String>(
            value: _tab,
            options: <SegmentOption<String>>[
              SegmentOption<String>(
                value: 'late',
                label: 'Retards',
                badge: '${alerts.lateCount}',
              ),
              SegmentOption<String>(
                value: 'day21',
                label: '21e jour',
                badge: '${alerts.day21Count}',
              ),
            ],
            onChanged: (String value) => setState(() => _tab = value),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: lateTab ? palette.dangerTint : palette.warningTint,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(
                  lateTab ? Icons.schedule_rounded : Icons.event_repeat_rounded,
                  size: 18,
                  color: lateTab ? palette.onDangerTint : palette.onWarningTint,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    lateTab
                        ? 'Factures dont la date de retour prévue est dépassée et '
                            'dont le matériel n\'est pas totalement rendu.'
                        : 'Factures où la dalle a été coulée il y a 21 jours ou plus, '
                            'et dont le matériel n\'est pas totalement rendu.',
                    style: context.texts.bodySmall?.copyWith(
                      color: lateTab
                          ? palette.onDangerTint
                          : palette.onWarningTint,
                      height: 1.4,
                      fontSize: 11.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (documents.isEmpty)
            SectionCard(
              child: EmptyState(
                icon: Icons.check_circle_outline_rounded,
                title: 'Aucune alerte',
                message: lateTab
                    ? 'Aucun retour en retard. Tout est sous contrôle.'
                    : 'Aucune facture n\'a encore atteint son 21e jour.',
                compact: true,
              ),
            )
          else
            AdaptiveGrid(
              minItemWidth: 390,
              maxColumns: 2,
              children: <Widget>[
                for (final RentalDocument document in documents)
                  _AlertCard(
                    document: document,
                    now: alerts.now,
                    late: lateTab,
                  ),
              ],
            ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(Icons.cloud_off_rounded, size: 14, color: palette.muted),
              const SizedBox(width: 5),
              Text(
                'Calculé sur le téléphone, fonctionne sans internet',
                style: context.texts.bodySmall?.copyWith(
                  color: palette.muted,
                  fontSize: 10.5,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AlertCard extends StatelessWidget {
  const _AlertCard({
    required this.document,
    required this.now,
    required this.late,
  });

  final RentalDocument document;
  final DateTime now;
  final bool late;

  String _remainingSummary() {
    final List<DocumentLine> lines = document.unreturnedLines;
    if (lines.isEmpty) return 'Tout est rendu.';
    return lines
        .map(
          (DocumentLine line) =>
              '${line.remainingQuantity} ${line.designation}',
        )
        .join(', ');
  }

  Future<void> _call(BuildContext context) async {
    final String? phone = (document.clientPhone ?? '').trim().isNotEmpty
        ? document.clientPhone
        : document.clientWhatsapp;
    final bool opened = await ContactLinks.openPhone(phone);
    if (!opened && context.mounted) {
      showAppSnackBar(
        context,
        'Aucun numéro ou appel indisponible.',
        isError: true,
      );
    }
  }

  Future<void> _whatsApp(BuildContext context) async {
    final String? phone = (document.clientWhatsapp ?? '').trim().isNotEmpty
        ? document.clientWhatsapp
        : document.clientPhone;
    final bool opened = await ContactLinks.openWhatsApp(
      phone,
      message: 'Bonjour ${document.clientDisplayName}, le matériel de la '
          'location ${document.number} est attendu. Merci de nous contacter.',
    );
    if (!opened && context.mounted) {
      showAppSnackBar(
        context,
        'Aucun numéro WhatsApp ou application indisponible.',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final int daysLate =
        late ? AppDate.daysLate(document.plannedReturnDate, now) : 0;

    return SectionCard(
      onTap: () => context.push('/document/${document.id}'),
      borderColor: late ? palette.danger.withOpacity(0.35) : null,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: <InlineSpan>[
                      TextSpan(
                        text: document.number,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: palette.primaryDeep,
                        ),
                      ),
                      TextSpan(
                        text: '  ·  ',
                        style: TextStyle(color: palette.line),
                      ),
                      TextSpan(
                        text: document.clientDisplayName,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  style: context.texts.bodyMedium?.copyWith(fontSize: 14),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              if (late)
                StatusChip(
                  label: '$daysLate j de retard',
                  tone: AppChipTone.danger,
                  icon: Icons.schedule_rounded,
                  dense: true,
                )
              else
                const StatusChip(
                  label: '21e jour atteint',
                  tone: AppChipTone.warning,
                  icon: Icons.event_repeat_rounded,
                  dense: true,
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            late
                ? 'Retour prévu le ${AppDate.format(document.plannedReturnDate)}'
                : 'Dalle le ${AppDate.format(document.slabDate)} → 21e jour le '
                    '${AppDate.format(document.twentyFirstDay)}',
            style: context.texts.bodySmall?.copyWith(
              color: palette.muted,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'À rendre : ${_remainingSummary()}',
            style: context.texts.bodySmall?.copyWith(
              color: palette.text,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 11),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _call(context),
                  icon: const Icon(Icons.call_outlined, size: 17),
                  label: const Text('Appeler'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 42),
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _whatsApp(context),
                  icon: const Icon(Icons.chat_bubble_outline_rounded, size: 17),
                  label: const Text('WhatsApp'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 42),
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
