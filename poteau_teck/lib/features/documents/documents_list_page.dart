import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/currency.dart';
import '../../core/utils/date_utils.dart';
import '../../data/models/enums.dart';
import '../../data/models/rental_document.dart';
import '../../providers/app_providers.dart';
import '../../widgets/adaptive_grid.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/page_frame.dart';
import '../../widgets/section_card.dart';
import '../../widgets/segmented_control.dart';
import '../../widgets/status_chip.dart';

enum _StatusFilter { all, open, closed }

class DocumentsListPage extends ConsumerStatefulWidget {
  const DocumentsListPage({super.key, required this.type});

  final DocumentType type;

  @override
  ConsumerState<DocumentsListPage> createState() => _DocumentsListPageState();
}

class _DocumentsListPageState extends ConsumerState<DocumentsListPage> {
  final TextEditingController _search = TextEditingController();
  _StatusFilter _filter = _StatusFilter.all;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isInvoice = widget.type.isInvoice;
    final AsyncValue<List<RentalDocument>> async =
        ref.watch(documentsAsyncProvider);
    final List<RentalDocument> source =
        (async.valueOrNull ?? const <RentalDocument>[])
            .where((RentalDocument document) => document.type == widget.type)
            .toList();

    final DateTime now = DateTime.now();
    final List<RentalDocument> visible = _applyFilters(source, now);
    final int totalOpen = source
        .where(
          (RentalDocument d) => isInvoice ? d.isOpen : !d.isQuoteExpired,
        )
        .length;
    final int totalClosed = source.length - totalOpen;

    final String query = _search.text.trim().toLowerCase();

    return PageFrame(
      maxWidth: 1180,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
        children: <Widget>[
          AppSegmented<DocumentType>(
            value: widget.type,
            options: const <SegmentOption<DocumentType>>[
              SegmentOption<DocumentType>(
                value: DocumentType.invoice,
                label: 'Locations',
              ),
              SegmentOption<DocumentType>(
                value: DocumentType.quote,
                label: 'Devis',
              ),
            ],
            onChanged: (DocumentType value) {
              context.go(
                value.isInvoice ? AppRoutes.locations : AppRoutes.quotes,
              );
            },
          ),
          const SizedBox(height: 12),
          _SummaryBar(
            isInvoice: isInvoice,
            count: source.length,
            amount: isInvoice
                ? source.fold<int>(
                    0,
                    (int sum, RentalDocument d) =>
                        sum + (d.isOpen && d.balanceDue > 0 ? d.balanceDue : 0),
                  )
                : source.fold<int>(
                    0,
                    (int sum, RentalDocument d) => sum + d.totalAmount,
                  ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: isInvoice
                  ? 'Rechercher un client, un numéro, un chantier…'
                  : 'Rechercher un devis ou un client…',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: query.isEmpty
                  ? null
                  : IconButton(
                      onPressed: () {
                        _search.clear();
                        setState(() {});
                      },
                      icon: const Icon(Icons.close_rounded),
                      tooltip: 'Effacer',
                    ),
            ),
          ),
          const SizedBox(height: 10),
          AppSegmented<_StatusFilter>(
            scrollable: true,
            value: _filter,
            options: <SegmentOption<_StatusFilter>>[
              SegmentOption<_StatusFilter>(
                value: _StatusFilter.all,
                label: isInvoice ? 'Toutes' : 'Tous',
                badge: '${source.length}',
              ),
              SegmentOption<_StatusFilter>(
                value: _StatusFilter.open,
                label: isInvoice ? 'Ouvertes' : 'Valables',
                badge: '${totalOpen}',
              ),
              SegmentOption<_StatusFilter>(
                value: _StatusFilter.closed,
                label: isInvoice ? 'Fermées' : 'Expirés',
                badge: '${totalClosed}',
              ),
            ],
            onChanged: (_StatusFilter value) => setState(() => _filter = value),
          ),
          const SizedBox(height: 14),
          if (async.isLoading && source.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (async.hasError)
            SectionCard(
              child: EmptyState(
                icon: Icons.error_outline_rounded,
                title: 'Lecture impossible',
                message: 'Les documents n\'ont pas pu être chargés.',
                actionLabel: 'Réessayer',
                onAction: () => ref.invalidate(documentsAsyncProvider),
                compact: true,
              ),
            )
          else if (source.isEmpty)
            SectionCard(
              child: EmptyState(
                icon: isInvoice
                    ? Icons.receipt_long_outlined
                    : Icons.request_quote_outlined,
                title: isInvoice
                    ? 'Aucune location enregistrée'
                    : 'Aucun devis enregistré',
                message: isInvoice
                    ? 'Créez votre première location : le stock sera mis à jour automatiquement.'
                    : 'Préparez un devis pour votre client, sans toucher au stock.',
                actionLabel: isInvoice ? 'Nouvelle location' : 'Nouveau devis',
                onAction: () => context.push(
                  '${AppRoutes.newDocument}?type=${widget.type.queryValue}',
                ),
              ),
            )
          else if (visible.isEmpty)
            SectionCard(
              child: EmptyState(
                icon: Icons.search_off_rounded,
                title: 'Aucun résultat',
                message:
                    'Aucun document ne correspond à votre recherche ou au filtre choisi.',
                actionLabel: 'Effacer les filtres',
                onAction: () {
                  _search.clear();
                  setState(() => _filter = _StatusFilter.all);
                },
                compact: true,
              ),
            )
          else
            AdaptiveGrid(
              minItemWidth: 390,
              maxColumns: 2,
              spacing: 10,
              children: <Widget>[
                for (final RentalDocument document in visible)
                  _DocumentCard(document: document, now: now),
              ],
            ),
        ],
      ),
    );
  }

  List<RentalDocument> _applyFilters(
    List<RentalDocument> source,
    DateTime now,
  ) {
    final String query = _search.text.trim().toLowerCase();
    final List<RentalDocument> result = source.where((RentalDocument document) {
      final bool matchesQuery = query.isEmpty ||
          document.number.toLowerCase().contains(query) ||
          document.clientName.toLowerCase().contains(query) ||
          (document.site ?? '').toLowerCase().contains(query) ||
          (document.clientPhone ?? '').contains(query);

      final bool matchesFilter = switch (_filter) {
        _StatusFilter.all => true,
        _StatusFilter.open =>
          widget.type.isInvoice ? document.isOpen : !document.isQuoteExpired,
        _StatusFilter.closed =>
          widget.type.isInvoice ? document.isClosed : document.isQuoteExpired,
      };

      return matchesQuery && matchesFilter;
    }).toList();

    int rank(RentalDocument document) {
      if (document.isInvoice) {
        if (document.isLate(now)) return 0;
        if (document.isOpen) return 1;
        return 2;
      }
      return document.isQuoteExpired ? 1 : 0;
    }

    result.sort((RentalDocument a, RentalDocument b) {
      final int byRank = rank(a).compareTo(rank(b));
      if (byRank != 0) return byRank;
      return b.createdAt.compareTo(a.createdAt);
    });
    return result;
  }
}

class _SummaryBar extends StatelessWidget {
  const _SummaryBar({
    required this.isInvoice,
    required this.count,
    required this.amount,
  });

  final bool isInvoice;
  final int count;
  final int amount;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: palette.primaryTint,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            isInvoice
                ? Icons.receipt_long_rounded
                : Icons.request_quote_rounded,
            size: 19,
            color: palette.onPrimaryTint,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$count ${isInvoice ? 'location' : 'devis'}'
              '${count > 1 ? (isInvoice ? 's' : '') : ''}',
              style: context.texts.bodyMedium?.copyWith(
                color: palette.onPrimaryTint,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                isInvoice ? 'Reste à recevoir' : 'Montant proposé',
                style: context.texts.bodySmall?.copyWith(
                  color: palette.onPrimaryTint.withOpacity(0.8),
                  fontSize: 10.5,
                ),
              ),
              Text(
                formatFcfa(amount),
                style: context.texts.labelLarge?.copyWith(
                  color: palette.onPrimaryTint,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DocumentCard extends StatelessWidget {
  const _DocumentCard({required this.document, required this.now});

  final RentalDocument document;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final bool invoice = document.isInvoice;
    final bool late = invoice && document.isLate(now);
    final bool day21 =
        invoice && !late && document.isTwentyFirstDayReached(now);
    final bool expired = !invoice && document.isQuoteExpired;

    final StatusChip chip;
    if (late) {
      chip = const StatusChip(
        label: 'Retard',
        tone: AppChipTone.danger,
        icon: Icons.schedule_rounded,
      );
    } else if (invoice && document.isClosed) {
      chip = const StatusChip(
        label: 'Fermée',
        tone: AppChipTone.outline,
        icon: Icons.lock_outline_rounded,
      );
    } else if (invoice) {
      chip = const StatusChip(
        label: 'Ouverte',
        tone: AppChipTone.success,
        icon: Icons.lock_open_rounded,
      );
    } else if (expired) {
      chip = const StatusChip(
        label: 'Expiré',
        tone: AppChipTone.warning,
        icon: Icons.event_busy_rounded,
      );
    } else {
      chip = const StatusChip(
        label: 'Valable',
        tone: AppChipTone.primary,
        icon: Icons.verified_outlined,
      );
    }

    final String dateLine = invoice
        ? 'Retour prévu le ${AppDate.format(document.plannedReturnDate)}'
        : 'Valable jusqu\'au ${AppDate.format(document.validUntil)}';
    final String amountLabel =
        invoice ? (document.isClosed ? 'Total' : 'Reste à payer') : 'Montant';
    final int amount = invoice
        ? (document.isClosed ? document.payableAmount : document.balanceDue)
        : document.totalAmount;

    final String semanticLabel =
        '${document.number}, ${document.clientDisplayName}. $dateLine. '
        '$amountLabel : ${formatFcfa(amount)}'
        '${late ? '. En retard' : ''}';

    return Semantics(
      container: true,
      button: true,
      label: semanticLabel,
      onTap: () => context.push('${AppRoutes.documentDetail}/${document.id}'),
      excludeSemantics: true,
      child: SectionCard(
        onTap: () => context.push('${AppRoutes.documentDetail}/${document.id}'),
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
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.texts.bodyMedium?.copyWith(fontSize: 14),
                  ),
                ),
                const SizedBox(width: 8),
                chip,
              ],
            ),
            const SizedBox(height: 5),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    '$dateLine · ${AppDate.durationLabel(document.durationDays)}',
                    style: context.texts.bodySmall?.copyWith(
                      color: palette.muted,
                      fontSize: 12,
                    ),
                  ),
                ),
                if ((document.site ?? '').trim().isNotEmpty)
                  Flexible(
                    child: Text(
                      document.site!.trim(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: context.texts.bodySmall?.copyWith(
                        color: palette.muted,
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            ),
            if (late) ...<Widget>[
              const SizedBox(height: 5),
              Text(
                AppDate.lateLabel(document.plannedReturnDate, now),
                style: context.texts.bodySmall?.copyWith(
                  color: palette.danger,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ] else if (day21) ...<Widget>[
              const SizedBox(height: 5),
              Text(
                '21e jour atteint · ${document.unreturnedPieces} pièce(s) à rendre',
                style: context.texts.bodySmall?.copyWith(
                  color: palette.warning,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Divider(height: 1, color: palette.lineSoft),
            const SizedBox(height: 9),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    amountLabel,
                    style: context.texts.bodySmall?.copyWith(
                      color: palette.muted,
                      fontSize: 12,
                    ),
                  ),
                ),
                Text(
                  formatFcfa(amount),
                  style: context.texts.titleMedium?.copyWith(
                    fontSize: 15,
                    color: amount > 0 ? palette.text : palette.muted,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: palette.muted,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
