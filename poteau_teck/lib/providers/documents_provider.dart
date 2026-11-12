import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/audit_entry.dart';
import '../data/models/rental_document.dart';
import 'storage_providers.dart';

final StreamProvider<List<RentalDocument>> documentsAsyncProvider =
    StreamProvider<List<RentalDocument>>(
  (Ref ref) => ref.watch(documentRepositoryProvider).watchAll(),
);

final StreamProvider<List<RentalDocument>> allDocumentsAsyncProvider =
    StreamProvider<List<RentalDocument>>(
  (Ref ref) =>
      ref.watch(documentRepositoryProvider).watchAll(includeDeleted: true),
);

final Provider<List<RentalDocument>> documentsProvider =
    Provider<List<RentalDocument>>(
  (Ref ref) =>
      ref.watch(documentsAsyncProvider).valueOrNull ?? const <RentalDocument>[],
);

/// Tous les documents, y compris supprimés en douceur : utilisé par les
/// bilans et le stock, qui ne doivent pas changer après suppression.
final Provider<List<RentalDocument>> allDocumentsProvider =
    Provider<List<RentalDocument>>(
  (Ref ref) =>
      ref.watch(allDocumentsAsyncProvider).valueOrNull ??
      const <RentalDocument>[],
);

final Provider<List<RentalDocument>> locationDocumentsProvider =
    Provider<List<RentalDocument>>((Ref ref) {
  return ref
      .watch(documentsProvider)
      .where((RentalDocument document) => document.isInvoice)
      .toList(growable: false);
});

final Provider<List<RentalDocument>> quoteDocumentsProvider =
    Provider<List<RentalDocument>>((Ref ref) {
  return ref
      .watch(documentsProvider)
      .where((RentalDocument document) => document.isQuote)
      .toList(growable: false);
});

final Provider<List<RentalDocument>> openLocationsProvider =
    Provider<List<RentalDocument>>((Ref ref) {
  return ref
      .watch(locationDocumentsProvider)
      .where((RentalDocument document) => document.isOpen)
      .toList(growable: false);
});

final documentByIdProvider = Provider.family<RentalDocument?, String>(
  (Ref ref, String id) {
    for (final RentalDocument document in ref.watch(documentsProvider)) {
      if (document.id == id) return document;
    }
    return null;
  },
);

final auditForDocumentProvider =
    StreamProvider.family<List<AuditEntry>, String>(
  (Ref ref, String documentId) =>
      ref.watch(auditRepositoryProvider).watchForDocument(documentId),
);

/// Facture issue d'un devis, si la transformation a déjà eu lieu.
final convertedInvoiceProvider = Provider.family<RentalDocument?, String>(
  (Ref ref, String quoteId) {
    for (final RentalDocument document in ref.watch(allDocumentsProvider)) {
      if (document.isInvoice && document.originDocumentId == quoteId) {
        return document;
      }
    }
    return null;
  },
);
