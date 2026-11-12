import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/services/audit_service.dart';
import '../data/services/client_service.dart';
import '../data/services/document_service.dart';
import '../data/services/material_service.dart';
import '../data/services/number_service.dart';
import '../data/services/pdf_service.dart';
import '../data/services/stock_service.dart';
import 'storage_providers.dart';

final Provider<StockService> stockServiceProvider = Provider<StockService>(
  (Ref ref) => const StockService(),
);

final Provider<PdfService> pdfServiceProvider = Provider<PdfService>(
  (Ref ref) => PdfService(),
);

final Provider<NumberService> numberServiceProvider = Provider<NumberService>(
  (Ref ref) => NumberService(
    settings: ref.watch(settingsRepositoryProvider),
    documents: ref.watch(documentRepositoryProvider),
    ranges: ref.watch(numberRangeStoreProvider),
  ),
);

final Provider<AuditService> auditServiceProvider = Provider<AuditService>(
  (Ref ref) => AuditService(ref.watch(auditRepositoryProvider)),
);

final Provider<DocumentService> documentServiceProvider =
    Provider<DocumentService>(
  (Ref ref) => DocumentService(
    documents: ref.watch(documentRepositoryProvider),
    materials: ref.watch(materialRepositoryProvider),
    movements: ref.watch(stockMovementRepositoryProvider),
    audit: ref.watch(auditServiceProvider),
    numbers: ref.watch(numberServiceProvider),
    stock: ref.watch(stockServiceProvider),
  ),
);

final Provider<MaterialService> materialServiceProvider =
    Provider<MaterialService>(
  (Ref ref) => MaterialService(ref.watch(materialRepositoryProvider)),
);

final Provider<ClientService> clientServiceProvider = Provider<ClientService>(
  (Ref ref) => ClientService(ref.watch(clientRepositoryProvider)),
);
