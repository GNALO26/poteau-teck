import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/contact_utils.dart';
import '../../core/utils/currency.dart';
import '../../core/utils/date_utils.dart';
import '../../core/utils/result.dart';
import '../../data/models/company_settings.dart';
import '../../data/models/enums.dart';
import '../../data/models/payment.dart';
import '../../data/models/rental_document.dart';
import '../../providers/app_providers.dart';
import '../../widgets/app_dialogs.dart';
import '../../widgets/document_paper.dart';
import '../../widgets/page_frame.dart';
import '../../widgets/section_card.dart';
import '../../widgets/status_chip.dart';
import 'widgets/payment_sheet.dart';
import 'widgets/return_sheet.dart';

enum _DetailMenu { edit, history, delete, copyToQuote }

class DocumentDetailPage extends ConsumerWidget {
  const DocumentDetailPage({super.key, required this.documentId});

  final String documentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<RentalDocument>> async =
        ref.watch(documentsAsyncProvider);
    if (async.isLoading && async.valueOrNull == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Document')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final RentalDocument? document =
        ref.watch(documentByIdProvider(documentId));
    if (document == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Document')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  Icons.search_off_rounded,
                  size: 44,
                  color: context.palette.muted,
                ),
                const SizedBox(height: 12),
                Text('Document introuvable', style: context.texts.titleLarge),
                const SizedBox(height: 6),
                Text(
                  'Il a peut-être été supprimé.',
                  style: context.texts.bodyMedium?.copyWith(
                    color: context.palette.muted,
                  ),
                ),
                const SizedBox(height: 20),
                OutlinedButton(
                  onPressed: () => context.go(AppRoutes.locations),
                  child: const Text('Retour aux locations'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return _DocumentDetailContent(document: document);
  }
}

class _DocumentDetailContent extends ConsumerWidget {
  const _DocumentDetailContent({required this.document});

  final RentalDocument document;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppPalette palette = context.palette;
    final CompanySettings settings = ref.watch(settingsProvider);
    final AuthState auth = ref.watch(authProvider);
    final bool isOwner = auth.user?.isOwner ?? false;
    final DateTime now = DateTime.now();

    final RentalDocument? convertedInvoice = document.isQuote
        ? ref.watch(convertedInvoiceProvider(document.id))
        : null;

    final bool late = document.isLate(now);
    final bool day21 = document.isTwentyFirstDayReached(now);
    final bool expired = document.isQuoteExpired;
    final int daysLate =
        late ? AppDate.daysLate(document.plannedReturnDate, now) : 0;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(document.numberDisplay),
            Text(
              '${document.type.label} · ${document.clientDisplayName}',
              style: context.texts.bodySmall?.copyWith(
                color: palette.muted,
                fontSize: 11,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: <Widget>[
          if (document.isOpen || isOwner || document.isInvoice)
            PopupMenuButton<_DetailMenu>(
              tooltip: 'Plus d\'actions',
              onSelected: (_DetailMenu action) {
                switch (action) {
                  case _DetailMenu.edit:
                    context.push(
                      '${AppRoutes.documentDetail}/${document.id}/edit',
                    );
                  case _DetailMenu.history:
                    context.push(
                      '${AppRoutes.documentDetail}/${document.id}/history',
                    );
                  case _DetailMenu.delete:
                    _delete(context, ref);
                  case _DetailMenu.copyToQuote:
                    _copyToQuote(context, ref);
                }
              },
              itemBuilder: (BuildContext context) =>
                  <PopupMenuEntry<_DetailMenu>>[
                if (document.isOpen)
                  const PopupMenuItem<_DetailMenu>(
                    value: _DetailMenu.edit,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.edit_outlined),
                      title: Text('Modifier'),
                    ),
                  ),
                if (isOwner)
                  const PopupMenuItem<_DetailMenu>(
                    value: _DetailMenu.history,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.history_rounded),
                      title: Text('Historique des modifications'),
                    ),
                  ),
                if (document.isInvoice)
                  const PopupMenuItem<_DetailMenu>(
                    value: _DetailMenu.copyToQuote,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.content_copy_rounded),
                      title: Text('Copier en devis'),
                    ),
                  ),
                if (isOwner && document.isClosed && document.isInvoice)
                  PopupMenuItem<_DetailMenu>(
                    value: _DetailMenu.delete,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.delete_outline_rounded,
                        color: palette.danger,
                      ),
                      title: Text(
                        'Supprimer',
                        style: TextStyle(color: palette.danger),
                      ),
                    ),
                  ),
              ],
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: PageFrame(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
          children: <Widget>[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                StatusChip(
                  label: document.type.label,
                  tone: AppChipTone.primary,
                  icon: document.isInvoice
                      ? Icons.receipt_long_outlined
                      : Icons.request_quote_outlined,
                ),
                if (document.isQuote)
                  StatusChip(
                    label: expired ? 'Expiré' : 'Valable',
                    tone: expired ? AppChipTone.warning : AppChipTone.success,
                    icon: expired
                        ? Icons.event_busy_rounded
                        : Icons.verified_outlined,
                  )
                else
                  StatusChip(
                    label: document.isOpen ? 'Ouverte' : 'Fermée',
                    tone: document.isOpen
                        ? AppChipTone.success
                        : AppChipTone.outline,
                    icon: document.isOpen
                        ? Icons.lock_open_rounded
                        : Icons.lock_outline_rounded,
                  ),
                if (late)
                  StatusChip(
                    label: 'Retard · $daysLate j',
                    tone: AppChipTone.danger,
                    icon: Icons.schedule_rounded,
                  ),
                if (!late && day21)
                  const StatusChip(
                    label: '21e jour atteint',
                    tone: AppChipTone.warning,
                    icon: Icons.event_repeat_rounded,
                  ),
                if (document.hasStockWarning)
                  const StatusChip(
                    label: 'Stock à vérifier',
                    tone: AppChipTone.warning,
                    icon: Icons.inventory_2_outlined,
                  ),
                if (expired)
                  const StatusChip(
                    label: 'Devis expiré',
                    tone: AppChipTone.warning,
                    icon: Icons.event_busy_rounded,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (late)
              _NoticeBanner(
                icon: Icons.schedule_rounded,
                color: palette.dangerTint,
                foreground: palette.onDangerTint,
                title:
                    'Retour en retard de $daysLate jour${daysLate > 1 ? 's' : ''}',
                message:
                    'Prévu le ${AppDate.format(document.plannedReturnDate)} · '
                    '${document.unreturnedPieces} pièce(s) à rendre.',
              )
            else if (day21)
              _NoticeBanner(
                icon: Icons.event_repeat_rounded,
                color: palette.warningTint,
                foreground: palette.onWarningTint,
                title: '21e jour atteint',
                message:
                    'Dalle le ${AppDate.format(document.slabDate)} → 21e jour le '
                    '${AppDate.format(document.twentyFirstDay)} · '
                    '${document.unreturnedPieces} pièce(s) à rendre.',
              ),
            if (late || day21) const SizedBox(height: 12),
            if (document.isClosed)
              _NoticeBanner(
                icon: Icons.lock_outline_rounded,
                color: palette.surfaceAlt,
                foreground: palette.text,
                title: 'Facture fermée',
                message:
                    'Le document est en lecture seule et rangé dans l\'historique.',
              )
            else if (document.isQuote && document.isQuoteExpired)
              _NoticeBanner(
                icon: Icons.event_busy_rounded,
                color: palette.warningTint,
                foreground: palette.onWarningTint,
                title: 'Devis expiré',
                message:
                    'Il était valable jusqu\'au ${AppDate.format(document.validUntil)}. '
                    'Vous pouvez tout de même le transformer en facture.',
              ),
            if (document.isClosed || (document.isQuote && expired))
              const SizedBox(height: 12),
            if (convertedInvoice != null) ...<Widget>[
              _ConvertedBanner(invoice: convertedInvoice),
              const SizedBox(height: 12),
            ],
            _Metrics(document: document, now: now),
            const SizedBox(height: 12),
            _ActionsCard(
              document: document,
              convertedInvoice: convertedInvoice,
              onPayment: () => _payment(context, ref),
              onReturn: () => _return(context, ref),
              onClose: () => _close(context, ref),
              onConvert: () => _convert(context, ref),
              onPdf: () => context.push(
                '${AppRoutes.documentDetail}/${document.id}/pdf',
              ),
              onEdit: () => context.push(
                '${AppRoutes.documentDetail}/${document.id}/edit',
              ),
              onWhatsApp: () => _whatsApp(context, settings),
              onCall: () => _call(context),
            ),
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Icon(Icons.description_outlined,
                    size: 15, color: palette.muted),
                const SizedBox(width: 5),
                Text(
                  'Aperçu du document',
                  style: context.texts.labelMedium?.copyWith(
                    color: palette.muted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            DocumentPaper(document: document),
            if (document.payments.isNotEmpty) ...<Widget>[
              const SizedBox(height: 14),
              _PaymentsCard(
                document: document,
                onAdd: document.isOpen ? () => _payment(context, ref) : null,
              ),
            ],
            if (isOwner) ...<Widget>[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => context.push(
                    '${AppRoutes.documentDetail}/${document.id}/history',
                  ),
                  icon: const Icon(Icons.history_rounded, size: 18),
                  label: const Text('Historique des modifications'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _userName(WidgetRef ref) {
    final CompanySettings settings = ref.read(settingsProvider);
    final AuthState auth = ref.read(authProvider);
    final UserRole role = auth.user?.role ?? UserRole.employee;
    return auth.user?.resolveDisplayName(settings) ??
        (role.isOwner
            ? settings.ownerDisplayName
            : settings.employeeDisplayName);
  }

  Future<void> _payment(BuildContext context, WidgetRef ref) async {
    final PaymentDraft? draft =
        await showPaymentSheet(context, document: document);
    if (draft == null || !context.mounted) return;

    final Result<Payment> result =
        await ref.read(documentServiceProvider).addPayment(
              document,
              amount: draft.amount,
              date: draft.date,
              userName: _userName(ref),
            );
    if (!context.mounted) return;

    switch (result) {
      case Ok<Payment>(:final Payment value):
        showAppSnackBar(
          context,
          'Paiement de ${formatFcfa(value.amount)} enregistré.',
          isSuccess: true,
        );
      case Err<Payment>(:final String message):
        showAppSnackBar(context, message, isError: true);
    }
  }

  Future<void> _return(BuildContext context, WidgetRef ref) async {
    final ReturnDraft? draft =
        await showReturnSheet(context, document: document);
    if (draft == null || !context.mounted) return;

    final Result<void> result =
        await ref.read(documentServiceProvider).addReturn(
              document,
              lineId: draft.lineId,
              quantity: draft.quantity,
              date: draft.date,
              userName: _userName(ref),
            );
    if (!context.mounted) return;

    switch (result) {
      case Ok<void>():
        showAppSnackBar(context, 'Retour enregistré.', isSuccess: true);
      case Err<void>(:final String message):
        showAppSnackBar(context, message, isError: true);
    }
  }

  Future<void> _close(BuildContext context, WidgetRef ref) async {
    if (!document.canClose) {
      final List<String> reasons = <String>[
        if (document.hasUnreturned)
          '${document.unreturnedPieces} pièce(s) ne sont pas rendues',
        if (document.balanceDue > 0)
          '${formatFcfa(document.balanceDue)} restent à payer',
      ];
      await showMessageDialog(
        context,
        title: 'Fermeture impossible',
        message: reasons.join(' et ').isEmpty
            ? 'La facture ne peut pas être fermée pour le moment.'
            : '${reasons.join(' et ')}.',
      );
      return;
    }

    final bool confirmed = await showConfirmDialog(
      context,
      title: 'Fermer la facture ?',
      message: 'La facture ${document.number} sera verrouillée et rangée dans '
          'l\'historique. Elle restera consultable.',
      confirmLabel: 'Fermer',
      icon: Icons.lock_outline_rounded,
    );
    if (!confirmed || !context.mounted) return;

    final Result<void> result = await ref
        .read(documentServiceProvider)
        .close(document, userName: _userName(ref));
    if (!context.mounted) return;

    switch (result) {
      case Ok<void>():
        showAppSnackBar(context, 'Facture fermée.', isSuccess: true);
      case Err<void>(:final String message):
        showAppSnackBar(context, message, isError: true);
    }
  }

  Future<void> _convert(BuildContext context, WidgetRef ref) async {
    final bool confirmed = await showConfirmDialog(
      context,
      title: 'Transformer en facture ?',
      message:
          'Le devis ${document.number} sera copié dans une nouvelle facture, '
          'avec un nouveau numéro et la sortie de stock correspondante.',
      confirmLabel: 'Créer la facture',
      icon: Icons.swap_horiz_rounded,
    );
    if (!confirmed || !context.mounted) return;

    final Result<RentalDocument> result = await ref
        .read(documentServiceProvider)
        .convertQuoteToInvoice(document, userName: _userName(ref));
    if (!context.mounted) return;

    switch (result) {
      case Ok<RentalDocument>(:final RentalDocument value):
        showAppSnackBar(
          context,
          'Facture ${value.number} créée.',
          isSuccess: true,
        );
        context.push('${AppRoutes.documentDetail}/${value.id}');
      case Err<RentalDocument>(:final String message):
        showAppSnackBar(context, message, isError: true);
    }
  }

  Future<void> _copyToQuote(BuildContext context, WidgetRef ref) async {
    final bool confirmed = await showConfirmDialog(
      context,
      title: 'Copier en devis ?',
      message:
          'Un nouveau devis sera créé à partir de la facture ${document.number}. '
          'Le stock, les paiements et les retours ne sont pas modifiés.',
      confirmLabel: 'Créer le devis',
      icon: Icons.content_copy_rounded,
    );
    if (!confirmed || !context.mounted) return;

    final Result<RentalDocument> result = await ref
        .read(documentServiceProvider)
        .convertInvoiceToQuote(document, userName: _userName(ref));
    if (!context.mounted) return;

    switch (result) {
      case Ok<RentalDocument>(:final RentalDocument value):
        showAppSnackBar(
          context,
          'Devis ${value.number} créé.',
          isSuccess: true,
        );
        context.push('${AppRoutes.documentDetail}/${value.id}');
      case Err<RentalDocument>(:final String message):
        showAppSnackBar(context, message, isError: true);
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final bool confirmed = await showConfirmDialog(
      context,
      title: 'Supprimer la facture ?',
      message: 'La facture ${document.number} disparaîtra des listes. '
          'Les bilans et le stock restent inchangés (suppression douce).',
      confirmLabel: 'Supprimer',
      danger: true,
      icon: Icons.delete_outline_rounded,
    );
    if (!confirmed || !context.mounted) return;

    final UserRole role =
        ref.read(authProvider).user?.role ?? UserRole.employee;
    final Result<void> result = await ref
        .read(documentServiceProvider)
        .softDelete(document, role: role, userName: _userName(ref));
    if (!context.mounted) return;

    switch (result) {
      case Ok<void>():
        showAppSnackBar(context, 'Facture supprimée.', isSuccess: true);
        context.go(AppRoutes.locations);
      case Err<void>(:final String message):
        showAppSnackBar(context, message, isError: true);
    }
  }

  Future<void> _whatsApp(
    BuildContext context,
    CompanySettings settings,
  ) async {
    final String? phone = (document.clientWhatsapp ?? '').trim().isNotEmpty
        ? document.clientWhatsapp
        : document.clientPhone;
    if ((phone ?? '').trim().isEmpty) {
      showAppSnackBar(
        context,
        'Aucun numéro de téléphone pour ce client.',
        isError: true,
      );
      return;
    }

    final String message = document.isInvoice
        ? 'Bonjour ${document.clientDisplayName}, voici votre facture '
            '${document.number} chez ${settings.name}. '
            'Reste à payer : ${formatFcfa(document.balanceDue)}. '
            'Retour prévu le ${AppDate.format(document.plannedReturnDate)}. Merci.'
        : 'Bonjour ${document.clientDisplayName}, voici votre devis '
            '${document.number} chez ${settings.name}. '
            'Montant : ${formatFcfa(document.payableAmount)}. '
            'Valable jusqu\'au ${AppDate.format(document.validUntil)}.';

    final bool opened =
        await ContactLinks.openWhatsApp(phone, message: message);
    if (!opened && context.mounted) {
      showAppSnackBar(
        context,
        'Impossible d\'ouvrir WhatsApp sur cet appareil.',
        isError: true,
      );
    }
  }

  Future<void> _call(BuildContext context) async {
    final String? phone = (document.clientPhone ?? '').trim().isNotEmpty
        ? document.clientPhone
        : document.clientWhatsapp;
    if ((phone ?? '').trim().isEmpty) {
      showAppSnackBar(
        context,
        'Aucun numéro de téléphone pour ce client.',
        isError: true,
      );
      return;
    }
    final bool opened = await ContactLinks.openPhone(phone);
    if (!opened && context.mounted) {
      showAppSnackBar(
        context,
        'Impossible de lancer l\'appel sur cet appareil.',
        isError: true,
      );
    }
  }
}

class _NoticeBanner extends StatelessWidget {
  const _NoticeBanner({
    required this.icon,
    required this.color,
    required this.foreground,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final Color color;
  final Color foreground;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 20, color: foreground),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: context.texts.titleSmall?.copyWith(color: foreground),
                ),
                const SizedBox(height: 2),
                Text(
                  message,
                  style: context.texts.bodySmall?.copyWith(
                    color: foreground.withOpacity(0.85),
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

class _ConvertedBanner extends StatelessWidget {
  const _ConvertedBanner({required this.invoice});

  final RentalDocument invoice;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: palette.primaryTint,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            Icons.check_circle_outline_rounded,
            size: 20,
            color: palette.onPrimaryTint,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Déjà transformé en facture',
                  style: context.texts.titleSmall?.copyWith(
                    color: palette.onPrimaryTint,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'La facture ${invoice.number} reprend ce devis et a déduit le stock.',
                  style: context.texts.bodySmall?.copyWith(
                    color: palette.onPrimaryTint.withOpacity(0.85),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: () =>
                      context.push('${AppRoutes.documentDetail}/${invoice.id}'),
                  style: TextButton.styleFrom(
                    foregroundColor: palette.onPrimaryTint,
                    minimumSize: const Size(0, 34),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                  ),
                  child: Text('Ouvrir ${invoice.number} →'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Metrics extends StatelessWidget {
  const _Metrics({required this.document, required this.now});

  final RentalDocument document;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final bool invoice = document.isInvoice;

    return SectionCard(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _Metric(
              label: invoice ? 'Reste à payer' : 'Montant',
              value: invoice
                  ? formatFcfa(document.balanceDue)
                  : formatFcfa(document.payableAmount),
              color: invoice && document.balanceDue > 0
                  ? palette.primaryDeep
                  : palette.text,
            ),
          ),
          _divider(palette),
          Expanded(
            child: _Metric(
              label: invoice ? 'Pièces à rendre' : 'Validité',
              value: invoice
                  ? '${document.unreturnedPieces}'
                  : AppDate.format(document.validUntil),
              color: invoice && document.unreturnedPieces > 0
                  ? palette.warning
                  : !invoice && document.isQuoteExpired
                      ? palette.warning
                      : palette.text,
            ),
          ),
          _divider(palette),
          Expanded(
            child: _Metric(
              label: invoice ? 'Retour prévu' : 'Matériels',
              value: invoice
                  ? AppDate.format(document.plannedReturnDate)
                  : '${document.lines.length}',
              color: invoice && document.isLate(now)
                  ? palette.danger
                  : palette.text,
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider(AppPalette palette) {
    return Container(
      width: 1,
      height: 36,
      color: palette.lineSoft,
      margin: const EdgeInsets.symmetric(horizontal: 4),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: context.texts.bodySmall?.copyWith(
              color: palette.muted,
              fontSize: 10.5,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: context.texts.titleMedium?.copyWith(
                color: color,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionsCard extends StatelessWidget {
  const _ActionsCard({
    required this.document,
    required this.convertedInvoice,
    required this.onPayment,
    required this.onReturn,
    required this.onClose,
    required this.onConvert,
    required this.onPdf,
    required this.onEdit,
    required this.onWhatsApp,
    required this.onCall,
  });

  final RentalDocument document;
  final RentalDocument? convertedInvoice;
  final VoidCallback onPayment;
  final VoidCallback onReturn;
  final VoidCallback onClose;
  final VoidCallback onConvert;
  final VoidCallback onPdf;
  final VoidCallback onEdit;
  final VoidCallback onWhatsApp;
  final VoidCallback onCall;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final bool invoice = document.isInvoice;
    final bool open = document.isOpen;
    final bool hasPhone = (document.clientPhone ?? '').trim().isNotEmpty ||
        (document.clientWhatsapp ?? '').trim().isNotEmpty;

    final List<Widget> primary = <Widget>[];
    if (invoice && open) {
      final bool canPay = document.balanceDue > 0;
      final bool canReturn = document.hasUnreturned;

      if (canPay && canReturn) {
        primary.add(
          Row(
            children: <Widget>[
              Expanded(
                child: FilledButton.icon(
                  onPressed: onPayment,
                  icon: const Icon(Icons.payments_outlined, size: 19),
                  label: const Text('Paiement'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onReturn,
                  icon: const Icon(Icons.assignment_return_outlined, size: 19),
                  label: const Text('Retour'),
                ),
              ),
            ],
          ),
        );
        primary.add(const SizedBox(height: 10));
      } else if (canPay) {
        primary.add(
          FilledButton.icon(
            onPressed: onPayment,
            icon: const Icon(Icons.payments_outlined, size: 19),
            label: const Text('Enregistrer un paiement'),
          ),
        );
        primary.add(const SizedBox(height: 10));
      } else if (canReturn) {
        primary.add(
          OutlinedButton.icon(
            onPressed: onReturn,
            icon: const Icon(Icons.assignment_return_outlined, size: 19),
            label: const Text('Enregistrer un retour'),
          ),
        );
        primary.add(const SizedBox(height: 10));
      }

      primary.add(
        FilledButton.icon(
          onPressed: document.canClose ? onClose : null,
          icon: const Icon(Icons.lock_outline_rounded, size: 19),
          label: const Text('Fermer la facture'),
        ),
      );
      final List<String> blockers = <String>[
        if (document.hasUnreturned)
          '${document.unreturnedPieces} pièce(s) à rendre',
        if (document.balanceDue > 0)
          '${formatFcfa(document.balanceDue)} à payer',
      ];
      if (blockers.isNotEmpty) {
        primary.add(
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Pour fermer : ${blockers.join(' · ')}.',
              style: context.texts.bodySmall?.copyWith(
                color: palette.muted,
                fontSize: 11.5,
              ),
            ),
          ),
        );
      }
    } else if (document.isQuote && convertedInvoice == null) {
      primary.add(
        FilledButton.icon(
          onPressed: onConvert,
          icon: const Icon(Icons.swap_horiz_rounded, size: 20),
          label: const Text('Transformer en facture'),
        ),
      );
      primary.add(const SizedBox(height: 4));
      primary.add(
        Text(
          'La facture reprendra ce devis et créera la sortie de stock.',
          style: context.texts.bodySmall?.copyWith(
            color: palette.muted,
            fontSize: 11.5,
          ),
        ),
      );
    }

    final List<_ActionTileData> tiles = <_ActionTileData>[
      if (open)
        _ActionTileData(
          icon: Icons.edit_outlined,
          title: 'Modifier',
          subtitle: 'Document ouvert',
          onTap: onEdit,
        ),
      _ActionTileData(
        icon: Icons.print_outlined,
        title: 'PDF / Imprimer',
        subtitle: 'Format A4',
        onTap: onPdf,
      ),
      if (hasPhone)
        _ActionTileData(
          icon: Icons.chat_bubble_outline_rounded,
          title: 'WhatsApp',
          subtitle:
              (document.clientWhatsapp ?? document.clientPhone ?? '').trim(),
          onTap: onWhatsApp,
        ),
      if (hasPhone)
        _ActionTileData(
          icon: Icons.call_outlined,
          title: 'Appeler',
          subtitle:
              (document.clientPhone ?? document.clientWhatsapp ?? '').trim(),
          onTap: onCall,
        ),
    ];

    return SectionCard(
      title: 'Actions',
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: palette.primaryTint,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          Icons.bolt_rounded,
          size: 21,
          color: palette.onPrimaryTint,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (primary.isNotEmpty) ...<Widget>[
            ...primary,
            const SizedBox(height: 14),
            Divider(height: 1, color: palette.lineSoft),
            const SizedBox(height: 14),
          ],
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final double width = (constraints.maxWidth - 10) / 2;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: <Widget>[
                  for (final _ActionTileData tile in tiles)
                    SizedBox(
                      width: width,
                      child: _ActionTile(data: tile),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ActionTileData {
  const _ActionTileData({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({required this.data});

  final _ActionTileData data;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Semantics(
      container: true,
      button: true,
      label: '${data.title}. ${data.subtitle}',
      onTap: data.onTap,
      excludeSemantics: true,
      child: Material(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: data.onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: palette.lineSoft),
            ),
            child: Row(
              children: <Widget>[
                Icon(data.icon, size: 20, color: palette.primaryDeep),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        data.title,
                        style: context.texts.labelLarge?.copyWith(
                          fontSize: 12.5,
                        ),
                      ),
                      Text(
                        data.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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
          ),
        ),
      ),
    );
  }
}

class _PaymentsCard extends StatelessWidget {
  const _PaymentsCard({required this.document, this.onAdd});

  final RentalDocument document;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final List<Payment> payments = document.payments.toList()
      ..sort((Payment a, Payment b) => b.date.compareTo(a.date));

    return SectionCard(
      title: 'Paiements',
      subtitle: 'Total payé : ${formatFcfa(document.paidAmount)}',
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: palette.primaryTint,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          Icons.payments_outlined,
          size: 20,
          color: palette.onPrimaryTint,
        ),
      ),
      trailing: onAdd == null
          ? null
          : TextButton(
              onPressed: onAdd,
              child: const Text('Ajouter'),
            ),
      child: Column(
        children: <Widget>[
          for (int i = 0; i < payments.length; i++) ...<Widget>[
            if (i > 0) Divider(height: 14, color: palette.lineSoft),
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        AppDate.format(payments[i].date),
                        style: context.texts.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      if (payments[i].userName.trim().isNotEmpty)
                        Text(
                          'Par ${payments[i].userName}',
                          style: context.texts.bodySmall?.copyWith(
                            color: palette.muted,
                            fontSize: 11,
                          ),
                        ),
                    ],
                  ),
                ),
                Text(
                  formatFcfa(payments[i].amount),
                  style: context.texts.titleSmall?.copyWith(
                    color: palette.primaryDeep,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
