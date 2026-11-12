import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/currency.dart';
import '../../core/utils/date_utils.dart';
import '../../core/utils/modal_visibility.dart';
import '../../data/models/payment.dart';
import '../../data/models/rental_document.dart';
import '../../providers/app_providers.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/page_frame.dart';
import '../../widgets/section_card.dart';
import '../../widgets/segmented_control.dart';
import '../../widgets/status_chip.dart';
import 'bilan_calculator.dart';

class BilansPage extends ConsumerStatefulWidget {
  const BilansPage({super.key});

  @override
  ConsumerState<BilansPage> createState() => _BilansPageState();
}

class _BilansPageState extends ConsumerState<BilansPage> {
  BilanPeriod _period = BilanPeriod.month;
  late DateTimeRange _customRange;

  @override
  void initState() {
    super.initState();
    final DateTime today = AppDate.today();
    _customRange = DateTimeRange(
      start: AppDate.startOfMonth(today),
      end: today,
    );
  }

  Future<void> _pickCustomRange() async {
    final DateTimeRange? picked = await trackModal<DateTimeRange>(
      () => showDateRangePicker(
        context: context,
        initialDateRange: _customRange,
        firstDate: DateTime(2000),
        lastDate: DateTime(2100),
        helpText: 'Période du bilan',
        saveText: 'Appliquer',
        cancelText: 'Annuler',
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _customRange = picked;
      _period = BilanPeriod.custom;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final AuthState auth = ref.watch(authProvider);
    final bool isOwner = auth.user?.isOwner ?? false;

    if (!isOwner) {
      return PageFrame(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: const <Widget>[
            SectionCard(
              child: EmptyState(
                icon: Icons.lock_outline_rounded,
                title: 'Accès réservé',
                message:
                    'Seul le propriétaire peut consulter les bilans et la recette.',
              ),
            ),
          ],
        ),
      );
    }

    final List<RentalDocument> documents = ref.watch(allDocumentsProvider);
    final BilanRange range = rangeForPeriod(
      _period,
      custom: DateTimeRangeLike(
        start: _customRange.start,
        end: _customRange.end,
      ),
    );
    final BilanData data = computeBilan(documents: documents, range: range);

    return PageFrame(
      maxWidth: 1080,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
        children: <Widget>[
          AppSegmented<BilanPeriod>(
            scrollable: true,
            value: _period,
            options: const <SegmentOption<BilanPeriod>>[
              SegmentOption<BilanPeriod>(
                value: BilanPeriod.day,
                label: 'Jour',
              ),
              SegmentOption<BilanPeriod>(
                value: BilanPeriod.month,
                label: 'Mois',
              ),
              SegmentOption<BilanPeriod>(
                value: BilanPeriod.year,
                label: 'Année',
              ),
              SegmentOption<BilanPeriod>(
                value: BilanPeriod.custom,
                label: 'Personnalisé',
              ),
            ],
            onChanged: (BilanPeriod value) {
              if (value == BilanPeriod.custom) {
                _pickCustomRange();
              } else {
                setState(() => _period = value);
              }
            },
          ),
          if (_period == BilanPeriod.custom) ...<Widget>[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _pickCustomRange,
              icon: const Icon(Icons.date_range_outlined, size: 19),
              label: Text(range.label),
            ),
          ],
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: palette.surfaceAlt,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: palette.lineSoft),
            ),
            child: Row(
              children: <Widget>[
                Icon(Icons.insights_rounded, size: 19, color: palette.muted),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    range.label,
                    style: context.texts.titleSmall?.copyWith(fontSize: 13),
                  ),
                ),
                StatusChip(
                  label: '${data.invoices.length} facture'
                      '${data.invoices.length > 1 ? 's' : ''}',
                  tone: AppChipTone.neutral,
                  dense: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: _SummaryTile(
                  label: 'Facturé',
                  amount: data.billed,
                  caption: 'au départ · net de remise',
                  icon: Icons.receipt_long_outlined,
                  color: palette.primaryDeep,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _SummaryTile(
                  label: 'Reçu',
                  amount: data.received,
                  caption: '${data.payments.length} encaissement'
                      '${data.payments.length > 1 ? 's' : ''}',
                  icon: Icons.payments_outlined,
                  color: palette.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: palette.warningTint,
              borderRadius: BorderRadius.circular(17),
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  Icons.hourglass_bottom_rounded,
                  size: 21,
                  color: palette.onWarningTint,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Reste à recevoir sur la période',
                    style: context.texts.bodyMedium?.copyWith(
                      color: palette.onWarningTint,
                    ),
                  ),
                ),
                Text(
                  formatFcfa(data.outstanding),
                  style: context.texts.titleLarge?.copyWith(
                    color: palette.onWarningTint,
                    fontSize: 21,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Par matériel',
            subtitle: 'Montants facturés sur la période',
            leading: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: palette.primaryTint,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.inventory_2_outlined,
                size: 20,
                color: palette.onPrimaryTint,
              ),
            ),
            child: data.byMaterial.isEmpty
                ? Text(
                    'Rien sur cette période.',
                    style: context.texts.bodyMedium?.copyWith(
                      color: palette.muted,
                    ),
                  )
                : Column(
                    children: <Widget>[
                      for (int i = 0;
                          i < data.byMaterial.length;
                          i++) ...<Widget>[
                        if (i > 0) const SizedBox(height: 11),
                        _BreakdownRow(
                          line: data.byMaterial[i],
                          maxAmount: data.byMaterial.first.amount,
                        ),
                      ],
                    ],
                  ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Facturé par date',
            subtitle: 'Compté à la date de départ',
            child: data.invoices.isEmpty
                ? Text(
                    'Aucune facture sur cette période.',
                    style: context.texts.bodyMedium?.copyWith(
                      color: palette.muted,
                    ),
                  )
                : Column(
                    children: <Widget>[
                      for (int i = 0;
                          i < data.invoices.length;
                          i++) ...<Widget>[
                        if (i > 0) Divider(height: 18, color: palette.lineSoft),
                        _InvoiceRow(document: data.invoices[i]),
                      ],
                    ],
                  ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Encaissements',
            subtitle: 'Comptés à la date du paiement',
            child: data.payments.isEmpty
                ? Text(
                    'Aucun encaissement sur cette période.',
                    style: context.texts.bodyMedium?.copyWith(
                      color: palette.muted,
                    ),
                  )
                : Column(
                    children: <Widget>[
                      for (int i = 0;
                          i < data.payments.length;
                          i++) ...<Widget>[
                        if (i > 0) Divider(height: 18, color: palette.lineSoft),
                        _PaymentRow(row: data.payments[i]),
                      ],
                    ],
                  ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(Icons.info_outline_rounded, size: 15, color: palette.muted),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Le facturé est compté à la date de départ, l\'encaissé à la '
                  'date du paiement. Les documents supprimés restent inclus pour '
                  'ne pas modifier les bilans passés.',
                  style: context.texts.bodySmall?.copyWith(
                    color: palette.muted,
                    fontSize: 11,
                    height: 1.45,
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

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
    required this.label,
    required this.amount,
    required this.caption,
    required this.icon,
    required this.color,
  });

  final String label;
  final int amount;
  final String caption;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return SectionCard(
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, size: 16, color: palette.muted),
              const SizedBox(width: 5),
              Text(
                label,
                style: context.texts.bodySmall?.copyWith(
                  color: palette.muted,
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatFcfa(amount),
              style: context.texts.titleLarge?.copyWith(
                fontSize: 19,
                color: color,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            caption,
            style: context.texts.bodySmall?.copyWith(
              color: palette.muted,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow({required this.line, required this.maxAmount});

  final BilanMaterialLine line;
  final int maxAmount;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final double ratio = maxAmount <= 0
        ? 0
        : (line.amount / maxAmount).clamp(0.0, 1.0).toDouble();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                line.name,
                style: context.texts.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              formatFcfa(line.amount),
              style: context.texts.titleSmall?.copyWith(fontSize: 13),
            ),
          ],
        ),
        const SizedBox(height: 4),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            return ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: Stack(
                children: <Widget>[
                  Container(height: 5, color: palette.lineSoft),
                  Container(
                    height: 5,
                    width: constraints.maxWidth * ratio,
                    color: palette.primary,
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class _InvoiceRow extends StatelessWidget {
  const _InvoiceRow({required this.document});

  final RentalDocument document;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return InkWell(
      onTap: () => context.push('/document/${document.id}'),
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 72,
              child: Text(
                AppDate.format(document.departureDate),
                style: context.texts.bodySmall?.copyWith(
                  color: palette.muted,
                  fontSize: 11.5,
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          document.number,
                          style: context.texts.labelMedium?.copyWith(
                            fontSize: 12,
                            color: palette.primaryDeep,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (document.isDeleted) ...<Widget>[
                        const SizedBox(width: 5),
                        const StatusChip(
                          label: 'supprimée',
                          tone: AppChipTone.outline,
                          dense: true,
                        ),
                      ],
                    ],
                  ),
                  Text(
                    '${document.clientDisplayName} · '
                    '${document.lines.length} ligne(s)',
                    style: context.texts.bodySmall?.copyWith(
                      color: palette.muted,
                      fontSize: 11,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              formatFcfa(document.payableAmount),
              style: context.texts.titleSmall?.copyWith(fontSize: 12.5),
            ),
          ],
        ),
      ),
    );
  }
}

class _PaymentRow extends StatelessWidget {
  const _PaymentRow({required this.row});

  final BilanPaymentRow row;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final Payment payment = row.payment;
    return InkWell(
      onTap: () => context.push('/document/${row.document.id}'),
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 72,
              child: Text(
                AppDate.format(payment.date),
                style: context.texts.bodySmall?.copyWith(
                  color: palette.muted,
                  fontSize: 11.5,
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '${row.document.number} · ${row.document.clientDisplayName}',
                    style: context.texts.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (payment.userName.trim().isNotEmpty)
                    Text(
                      'Reçu par ${payment.userName}',
                      style: context.texts.bodySmall?.copyWith(
                        color: palette.muted,
                        fontSize: 10.5,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              formatFcfa(payment.amount),
              style: context.texts.titleSmall?.copyWith(
                fontSize: 12.5,
                color: palette.primaryDeep,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
