import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/company_settings.dart';
import '../../data/models/enums.dart';
import '../../data/models/rental_document.dart';
import '../../data/services/pdf_service.dart';
import '../../providers/app_providers.dart';
import '../../widgets/app_dialogs.dart';
import '../../widgets/document_paper.dart';
import '../../widgets/page_frame.dart';

class DocumentPreviewPage extends ConsumerWidget {
  const DocumentPreviewPage({super.key, this.document});

  final RentalDocument? document;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (document == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Aperçu')),
        body: const Center(child: Text('Aucun document à prévisualiser.')),
      );
    }

    final CompanySettings settings = ref.watch(settingsProvider);
    final PdfService pdfService = ref.watch(pdfServiceProvider);
    final AppPalette palette = context.palette;
    final bool isDraft = document!.id.trim().isEmpty;

    Future<void> printDocument() async {
      try {
        await pdfService.printDocument(document!, settings);
      } catch (_) {
        if (context.mounted) {
          showAppSnackBar(
            context,
            'Impossible de générer le PDF sur cet appareil.',
            isError: true,
          );
        }
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('Aperçu · ${document!.type.label}'),
        actions: <Widget>[
          IconButton(
            onPressed: printDocument,
            icon: const Icon(Icons.print_outlined),
            tooltip: 'Imprimer / PDF',
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: PageFrame(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
          children: <Widget>[
            if (isDraft)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: palette.warningTint,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(
                      Icons.visibility_outlined,
                      size: 19,
                      color: palette.onWarningTint,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        'Ceci est un aperçu. Le numéro définitif sera attribué '
                        'à l\'enregistrement.',
                        style: context.texts.bodySmall?.copyWith(
                          color: palette.onWarningTint,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (isDraft) const SizedBox(height: 12),
            DocumentPaper(document: document!),
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: printDocument,
                    icon: const Icon(Icons.print_outlined, size: 19),
                    label: const Text('Imprimer / PDF'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: () {
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go(AppRoutes.home);
                      }
                    },
                    icon: const Icon(Icons.arrow_back_rounded, size: 19),
                    label: const Text('Retour au formulaire'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
