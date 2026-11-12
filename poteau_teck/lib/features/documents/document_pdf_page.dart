import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:printing/printing.dart';

import '../../core/constants.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/company_settings.dart';
import '../../data/models/rental_document.dart';
import '../../data/services/pdf_service.dart';
import '../../data/sync/sync_events.dart';
import '../../providers/app_providers.dart';
import '../../widgets/app_dialogs.dart';

class DocumentPdfPage extends ConsumerWidget {
  const DocumentPdfPage({super.key, required this.documentId});

  final String documentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final RentalDocument? document =
        ref.watch(documentByIdProvider(documentId));
    if (document == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('PDF')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text('Document introuvable', style: context.texts.titleLarge),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () => context.go(AppRoutes.locations),
                child: const Text('Retour aux locations'),
              ),
            ],
          ),
        ),
      );
    }

    final CompanySettings settings = ref.watch(settingsProvider);
    final PdfService pdfService = ref.watch(pdfServiceProvider);

    Future<void> share() async {
      try {
        final Uint8List bytes =
            await pdfService.buildDocument(document, settings);
        unawaited(ref.read(syncStoreProvider).enqueuePdf(document.id));
        SyncEvents.notifyMutation();
        await Printing.sharePdf(
          bytes: bytes,
          filename: pdfService.filenameFor(document),
        );
      } catch (_) {
        if (context.mounted) {
          showAppSnackBar(
            context,
            'Le partage n\'est pas disponible sur cet appareil.',
            isError: true,
          );
        }
      }
    }

    Future<void> printIt() async {
      try {
        unawaited(ref.read(syncStoreProvider).enqueuePdf(document.id));
        SyncEvents.notifyMutation();
        await pdfService.printDocument(document, settings);
      } catch (_) {
        if (context.mounted) {
          showAppSnackBar(
            context,
            'Impression impossible sur cet appareil.',
            isError: true,
          );
        }
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('PDF · ${document.numberDisplay}'),
        actions: <Widget>[
          IconButton(
            onPressed: printIt,
            icon: const Icon(Icons.print_outlined),
            tooltip: kIsWeb ? 'Imprimer / Enregistrer en PDF' : 'Imprimer',
          ),
          if (!kIsWeb)
            IconButton(
              onPressed: share,
              icon: const Icon(Icons.ios_share_rounded),
              tooltip: 'Partager le PDF',
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: PdfPreview(
        build: (format) => pdfService.buildDocument(document, settings),
        canChangePageFormat: false,
        canChangeOrientation: false,
        canDebug: false,
        useActions: false,
        pdfFileName: pdfService.filenameFor(document),
        loadingWidget: const Center(child: CircularProgressIndicator()),
        padding: const EdgeInsets.all(8),
        previewPageMargin: const EdgeInsets.all(8),
        scrollViewDecoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
        ),
      ),
    );
  }
}
