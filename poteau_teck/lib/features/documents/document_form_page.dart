import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/currency.dart';
import '../../core/utils/date_utils.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/result.dart';
import '../../data/models/client.dart';
import '../../data/models/company_settings.dart';
import '../../data/models/document_contact.dart';
import '../../data/models/document_line.dart';
import '../../data/models/enums.dart';
import '../../data/models/material.dart';
import '../../data/models/payment.dart';
import '../../data/models/rental_document.dart';
import '../../data/services/document_service.dart';
import '../../providers/app_providers.dart';
import '../../widgets/app_dialogs.dart';
import '../../widgets/inline_error.dart';
import '../../widgets/labeled_field.dart';
import '../../widgets/page_frame.dart';
import '../../widgets/section_card.dart';
import '../../widgets/segmented_control.dart';
import '../../widgets/status_chip.dart';
import '../clients/widgets/client_picker_sheet.dart';
import 'widgets/contacts_editor.dart';
import 'widgets/line_editor_sheet.dart';

/// Page d'édition. Résout le document existant avant de créer le formulaire.
class DocumentFormPage extends ConsumerWidget {
  const DocumentFormPage({
    super.key,
    this.documentId,
    this.initialType,
  });

  final String? documentId;
  final DocumentType? initialType;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (documentId == null) {
      return _DocumentForm(
        initialType: initialType ?? DocumentType.invoice,
      );
    }

    final AsyncValue<List<RentalDocument>> async =
        ref.watch(documentsAsyncProvider);
    if (async.isLoading && async.valueOrNull == null) {
      return const _LoadingScaffold();
    }

    final RentalDocument? document =
        ref.watch(documentByIdProvider(documentId!));
    if (document == null) {
      return const _MissingScaffold();
    }
    if (!document.isOpen || document.isDeleted) {
      return _LockedScaffold(document: document);
    }

    return _DocumentForm(
      key: ValueKey<String>(document.id),
      original: document,
      initialType: document.type,
    );
  }
}

class _LoadingScaffold extends StatelessWidget {
  const _LoadingScaffold();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Chargement…')),
      body: const Center(child: CircularProgressIndicator()),
    );
  }
}

class _MissingScaffold extends StatelessWidget {
  const _MissingScaffold();

  @override
  Widget build(BuildContext context) {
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
              Text(
                'Document introuvable',
                style: context.texts.titleLarge,
              ),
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
}

class _LockedScaffold extends StatelessWidget {
  const _LockedScaffold({required this.document});

  final RentalDocument document;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Modifier ${document.number}')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.lock_outline_rounded,
                size: 44,
                color: context.palette.muted,
              ),
              const SizedBox(height: 12),
              Text(
                'Document fermé',
                style: context.texts.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                'Une facture fermée est en lecture seule.',
                textAlign: TextAlign.center,
                style: context.texts.bodyMedium?.copyWith(
                  color: context.palette.muted,
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () => context.pushReplacement(
                  '${AppRoutes.documentDetail}/${document.id}',
                ),
                child: const Text('Voir le document'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DocumentForm extends ConsumerStatefulWidget {
  const _DocumentForm({
    super.key,
    this.original,
    required this.initialType,
  });

  final RentalDocument? original;
  final DocumentType initialType;

  @override
  ConsumerState<_DocumentForm> createState() => _DocumentFormState();
}

class _DocumentFormState extends ConsumerState<_DocumentForm> {
  late final TextEditingController _clientName;
  late final TextEditingController _clientPhone;
  late final TextEditingController _clientWhatsapp;
  late final TextEditingController _clientIfu;
  late final TextEditingController _site;
  late final TextEditingController _transport;
  late final TextEditingController _discount;
  late final TextEditingController _deposit;
  late final TextEditingController _contractText;
  late final TextEditingController _otherInfo;

  late DocumentType _type;
  late ClientType _clientType;
  String? _clientId;
  late DateTime _departure;
  late DateTime _plannedReturn;
  DateTime? _slabDate;
  DateTime? _validUntil;
  late bool _contractEnabled;
  late List<DocumentLine> _lines;
  late List<DocumentContact> _contacts;
  String? _clientNameError;
  String? _datesError;
  String? _linesError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final RentalDocument? original = widget.original;
    final CompanySettings settings = ref.read(settingsProvider);

    _type = original?.type ?? widget.initialType;
    _clientType = original?.clientType ?? ClientType.individual;
    _clientId = original?.clientId;
    _departure = original?.departureDate ?? AppDate.today();
    _plannedReturn =
        original?.plannedReturnDate ?? AppDate.addDays(AppDate.today(), 24);
    _slabDate = original?.slabDate;
    _validUntil = original?.validUntil ??
        (_type.isQuote
            ? AppDate.addDays(AppDate.today(), AppConstants.quoteValidityDays)
            : null);
    _contractEnabled = original?.contractEnabled ?? false;
    _lines = original == null
        ? <DocumentLine>[]
        : original.lines
            .map(
              (DocumentLine line) => line.copyWith(
                returns: line.returns
                    .map(
                      (LineReturn item) => LineReturn(
                        id: item.id,
                        quantity: item.quantity,
                        date: item.date,
                        userName: item.userName,
                      ),
                    )
                    .toList(),
              ),
            )
            .toList();
    _contacts = original == null
        ? <DocumentContact>[]
        : original.contacts
            .map(
              (DocumentContact contact) => DocumentContact(
                role: contact.role,
                name: contact.name,
                phone: contact.phone,
              ),
            )
            .toList();

    _clientName = TextEditingController(text: original?.clientName ?? '');
    _clientPhone = TextEditingController(text: original?.clientPhone ?? '');
    _clientWhatsapp =
        TextEditingController(text: original?.clientWhatsapp ?? '');
    _clientIfu = TextEditingController(text: original?.clientIfu ?? '');
    _site = TextEditingController(text: original?.site ?? '');
    _transport = TextEditingController(text: original?.transport ?? '');
    _discount = TextEditingController(
      text: original == null || original.discount == 0
          ? ''
          : '${original.discount}',
    );
    _deposit = TextEditingController(
      text: original == null || original.deposit == 0
          ? ''
          : '${original.deposit}',
    );
    _contractText = TextEditingController(
      text: original?.contractText ?? settings.contractText,
    );
    _otherInfo = TextEditingController(text: original?.otherInfo ?? '');
  }

  @override
  void dispose() {
    _clientName.dispose();
    _clientPhone.dispose();
    _clientWhatsapp.dispose();
    _clientIfu.dispose();
    _site.dispose();
    _transport.dispose();
    _discount.dispose();
    _deposit.dispose();
    _contractText.dispose();
    _otherInfo.dispose();
    super.dispose();
  }

  int get _discountValue => int.tryParse(_discount.text) ?? 0;

  int get _depositValue => int.tryParse(_deposit.text) ?? 0;

  int get _totalAmount =>
      _lines.fold<int>(0, (int sum, DocumentLine line) => sum + line.amount);

  int get _payableAmount => math.max(0, _totalAmount - _discountValue);

  int get _paidAmount => widget.original?.paidAmount ?? 0;

  int get _durationDays => AppDate.contractDuration(_departure, _plannedReturn);

  String get _title {
    if (widget.original != null) {
      return 'Modifier ${widget.original!.number}';
    }
    return _type.isInvoice ? 'Nouvelle location' : 'Nouveau devis';
  }

  String get _userName {
    final CompanySettings settings = ref.read(settingsProvider);
    final AuthState auth = ref.read(authProvider);
    return auth.user?.resolveDisplayName(settings) ??
        ((auth.user?.isOwner ?? true)
            ? settings.ownerDisplayName
            : settings.employeeDisplayName);
  }

  Future<void> _pickClient() async {
    final Client? client = await showClientPicker(context);
    if (client == null || !mounted) return;
    setState(() {
      _clientId = client.id;
      _clientType = client.type;
      _clientName.text = client.name;
      _clientIfu.text = client.ifu ?? '';
      _clientPhone.text = client.phone ?? '';
      _clientWhatsapp.text = client.whatsapp ?? '';
      _clientNameError = null;
    });
  }

  Future<void> _addLine() async {
    final DocumentLine? line = await _editLine(null);
    if (line == null || !mounted) return;
    setState(() {
      _lines.add(line);
      _linesError = null;
    });
  }

  Future<void> _editExistingLine(DocumentLine line) async {
    final DocumentLine? edited = await _editLine(line);
    if (edited == null || !mounted) return;
    setState(() {
      final int index = _lines.indexWhere(
        (DocumentLine item) => item.id == line.id,
      );
      if (index >= 0) _lines[index] = edited;
      _linesError = null;
    });
  }

  Future<DocumentLine?> _editLine(DocumentLine? line) {
    final List<RentalMaterial> materials = ref.read(allMaterialsProvider);
    final List<RentalDocument> documents = ref.read(allDocumentsProvider);
    final stockService = ref.read(stockServiceProvider);
    final Map<String, int> availability = <String, int>{
      for (final RentalMaterial material in materials)
        material.id: stockService.availableFor(
          material.id,
          materials: materials,
          documents: documents,
          excludingDocumentId: widget.original?.id,
        ),
    };

    return showLineEditorSheet(
      context,
      materials: materials,
      availability: availability,
      contractDays: math.max(1, _durationDays),
      initial: line,
      isInvoice: _type.isInvoice,
    );
  }

  void _removeLine(DocumentLine line) {
    if (line.returnedQuantity > 0) {
      showAppSnackBar(
        context,
        'Cette ligne a des retours : elle ne peut pas être retirée.',
        isError: true,
      );
      return;
    }
    setState(() {
      _lines.removeWhere((DocumentLine item) => item.id == line.id);
      _linesError = null;
    });
  }

  Map<String, String> _stockProblems(
    List<RentalMaterial> materials,
    List<RentalDocument> documents,
  ) {
    if (_type.isQuote) return <String, String>{};

    final Map<String, int> requested = <String, int>{};
    for (final DocumentLine line in _lines) {
      final String? id = line.materialId;
      if (id == null) continue;
      requested[id] = (requested[id] ?? 0) +
          (line.sold ? line.quantity : line.remainingQuantity);
    }

    final stockService = ref.read(stockServiceProvider);
    final Map<String, String> problems = <String, String>{};
    for (final MapEntry<String, int> entry in requested.entries) {
      final RentalMaterial? material = materials
          .where((RentalMaterial item) => item.id == entry.key)
          .firstOrNull;
      if (material == null) continue;
      final int available = stockService.availableFor(
        material.id,
        materials: materials,
        documents: documents,
        excludingDocumentId: widget.original?.id,
      );
      if (entry.value > available) {
        problems[material.id] =
            'Stock insuffisant : $available disponible${available > 1 ? 's' : ''}, '
            '${entry.value} demandé${entry.value > 1 ? 's' : ''}.';
      }
    }
    return problems;
  }

  RentalDocument _buildDraft({bool preview = false}) {
    final RentalDocument? original = widget.original;
    final String clientPhone = _clientPhone.text.trim();
    final String clientWhatsapp = _clientWhatsapp.text.trim();

    return RentalDocument(
      id: original?.id ?? '',
      type: _type,
      number: original?.number ?? (preview ? 'APERÇU' : ''),
      clientId: _clientId,
      clientName: _clientName.text.trim(),
      clientType: _clientType,
      clientIfu:
          _clientType == ClientType.company && _clientIfu.text.trim().isNotEmpty
              ? _clientIfu.text.trim()
              : null,
      clientPhone: clientPhone.isEmpty ? null : clientPhone,
      clientWhatsapp: clientWhatsapp.isEmpty ? null : clientWhatsapp,
      site: _site.text.trim().isEmpty ? null : _site.text.trim(),
      departureDate: _departure,
      plannedReturnDate: _plannedReturn,
      slabDate: _slabDate,
      transport: _transport.text.trim().isEmpty ? null : _transport.text.trim(),
      contractEnabled: _contractEnabled,
      contractText:
          _contractText.text.trim().isEmpty ? null : _contractText.text.trim(),
      otherInfo: _otherInfo.text.trim().isEmpty ? null : _otherInfo.text.trim(),
      deposit: _depositValue,
      discount: _discountValue,
      status: original?.status ?? DocumentStatus.open,
      validUntil: _type.isQuote
          ? (_validUntil ??
              AppDate.addDays(AppDate.today(), AppConstants.quoteValidityDays))
          : null,
      originDocumentId: original?.originDocumentId,
      createdBy: original?.createdBy ?? _userName,
      createdAt: original?.createdAt ?? DateTime.now(),
      closedAt: original?.closedAt,
      isDeleted: false,
      stockToVerify: original?.stockToVerify ?? false,
      contacts: _contacts,
      lines: _lines
          .map(
            (DocumentLine line) => line.copyWith(
              returns: line.returns
                  .map(
                    (LineReturn item) => LineReturn(
                      id: item.id,
                      quantity: item.quantity,
                      date: item.date,
                      userName: item.userName,
                    ),
                  )
                  .toList(),
            ),
          )
          .toList(),
      payments: original?.payments
              .map(
                (Payment payment) => Payment(
                  id: payment.id,
                  amount: payment.amount,
                  date: payment.date,
                  userName: payment.userName,
                ),
              )
              .toList() ??
          <Payment>[],
    );
  }

  void _preview() {
    if (_lines.isEmpty) {
      showAppSnackBar(
        context,
        'Ajoutez au moins une ligne avant d\'ouvrir l\'aperçu.',
        isError: true,
      );
      return;
    }
    context.push(AppRoutes.preview, extra: _buildDraft(preview: true));
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_clientName.text.trim().isEmpty) {
      setState(() => _clientNameError = 'Indiquez le nom du client.');
      showAppSnackBar(context, 'Indiquez le nom du client.', isError: true);
      return;
    }
    if (_lines.isEmpty) {
      setState(() => _linesError = 'Ajoutez au moins une ligne.');
      showAppSnackBar(context, 'Ajoutez au moins une ligne.', isError: true);
      return;
    }
    if (AppDate.day(_plannedReturn).isBefore(AppDate.day(_departure))) {
      setState(
        () => _datesError =
            'La date de retour ne peut pas précéder la date de départ.',
      );
      showAppSnackBar(
        context,
        'La date de retour ne peut pas précéder la date de départ.',
        isError: true,
      );
      return;
    }
    if (_type.isQuote && _validUntil == null) {
      setState(
        () => _datesError = 'Indiquez la date de validité du devis.',
      );
      showAppSnackBar(
        context,
        'Indiquez la date de validité du devis.',
        isError: true,
      );
      return;
    }

    setState(() => _saving = true);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);

    try {
      final RentalDocument draft = _buildDraft();
      final DocumentService service = ref.read(documentServiceProvider);

      final Result<void> validation = service.validateDraft(
        draft,
        excludingDocumentId: widget.original?.id,
      );
      if (validation is Err<void>) {
        if (!mounted) return;
        setState(() => _saving = false);
        showAppSnackBar(context, validation.message, isError: true);
        return;
      }

      final Client client =
          await ref.read(clientServiceProvider).upsertForDocument(
                clientId: _clientId,
                type: _clientType,
                name: _clientName.text.trim(),
                ifu: _clientType == ClientType.company ? _clientIfu.text : null,
                phone: _clientPhone.text,
                whatsapp: _clientWhatsapp.text,
              );
      draft.clientId = client.id;

      final Result<RentalDocument> result;
      if (widget.original == null) {
        result = await service.create(draft, userName: _userName);
      } else {
        result = await service.update(
          widget.original!,
          draft,
          userName: _userName,
        );
      }

      if (!mounted) return;

      switch (result) {
        case Ok<RentalDocument>(:final RentalDocument value):
          messenger.hideCurrentSnackBar();
          messenger.showSnackBar(
            SnackBar(
              backgroundColor: context.palette.primaryDeep,
              content: Row(
                children: <Widget>[
                  const Icon(
                    Icons.check_circle_outline_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.original == null
                          ? '${value.type.label} ${value.number} '
                              '${value.type.isInvoice ? 'enregistrée' : 'enregistré'}'
                          : 'Modifications enregistrées',
                      style: context.texts.bodyMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
          if (widget.original == null) {
            context.pushReplacement(
              '${AppRoutes.documentDetail}/${value.id}',
            );
          } else if (context.canPop()) {
            context.pop();
          } else {
            context.go('${AppRoutes.documentDetail}/${value.id}');
          }
        case Err<RentalDocument>(:final String message):
          setState(() => _saving = false);
          showAppSnackBar(context, message, isError: true);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnackBar(
        context,
        'Enregistrement impossible. Réessayez dans un instant.',
        isError: true,
      );
      debugPrint('Erreur enregistrement document : $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final List<RentalMaterial> allMaterials = ref.watch(allMaterialsProvider);
    final List<RentalDocument> allDocuments = ref.watch(allDocumentsProvider);
    final Map<String, String> problems =
        _stockProblems(allMaterials, allDocuments);

    return Scaffold(
      appBar: AppBar(
        title: Text(_title),
        actions: <Widget>[
          IconButton(
            onPressed: _saving ? null : _preview,
            icon: const Icon(Icons.visibility_outlined),
            tooltip: 'Aperçu',
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: PageFrame(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: <Widget>[
            if (widget.original == null) ...<Widget>[
              AppSegmented<DocumentType>(
                value: _type,
                options: const <SegmentOption<DocumentType>>[
                  SegmentOption<DocumentType>(
                    value: DocumentType.invoice,
                    label: 'Facture',
                  ),
                  SegmentOption<DocumentType>(
                    value: DocumentType.quote,
                    label: 'Devis',
                  ),
                ],
                onChanged: (DocumentType value) {
                  setState(() {
                    _type = value;
                    if (value.isQuote && _validUntil == null) {
                      _validUntil = AppDate.addDays(
                        AppDate.today(),
                        AppConstants.quoteValidityDays,
                      );
                    }
                  });
                },
              ),
              const SizedBox(height: 7),
              Text(
                _type.isInvoice
                    ? 'La facture sort le matériel du stock et suit les retours.'
                    : 'Le devis ne touche pas au stock. Il peut être transformé en facture.',
                style: context.texts.bodySmall?.copyWith(
                  color: palette.muted,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 14),
            ] else ...<Widget>[
              Row(
                children: <Widget>[
                  StatusChip(
                    label: _type.label,
                    tone: AppChipTone.primary,
                    icon: Icons.description_outlined,
                  ),
                  const SizedBox(width: 8),
                  StatusChip(
                    label: 'Ouverte',
                    tone: AppChipTone.success,
                    icon: Icons.lock_open_rounded,
                  ),
                ],
              ),
              const SizedBox(height: 14),
            ],
            SectionCard(
              title: 'Client',
              leading: _sectionIcon(Icons.person_outline_rounded),
              trailing: IconButton(
                onPressed: _pickClient,
                icon: const Icon(Icons.contacts_outlined),
                tooltip: 'Choisir dans le carnet',
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  FieldGroup(
                    label: 'Nom du client',
                    requiredField: true,
                    helper:
                        'Saisissez un nouveau nom ou choisissez un client du carnet.',
                    child: TextField(
                      controller: _clientName,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      onChanged: (_) {
                        if (_clientNameError != null) {
                          setState(() => _clientNameError = null);
                        }
                      },
                      decoration: InputDecoration(
                        hintText: 'Particulier ou entreprise',
                        errorText: _clientNameError,
                        errorMaxLines: 2,
                      ),
                    ),
                  ),
                  const SizedBox(height: 13),
                  FieldGroup(
                    label: 'Type de client',
                    child: AppSegmented<ClientType>(
                      value: _clientType,
                      options: const <SegmentOption<ClientType>>[
                        SegmentOption<ClientType>(
                          value: ClientType.individual,
                          label: 'Particulier',
                        ),
                        SegmentOption<ClientType>(
                          value: ClientType.company,
                          label: 'Entreprise',
                        ),
                      ],
                      onChanged: (ClientType value) =>
                          setState(() => _clientType = value),
                    ),
                  ),
                  if (_clientType == ClientType.company) ...<Widget>[
                    const SizedBox(height: 13),
                    FieldGroup(
                      label: 'IFU de l\'entreprise',
                      child: TextField(
                        controller: _clientIfu,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          hintText: 'Numéro IFU',
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 13),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: FieldGroup(
                          label: 'Téléphone',
                          child: TextField(
                            controller: _clientPhone,
                            keyboardType: TextInputType.phone,
                            inputFormatters: AppInput.phone,
                            decoration: const InputDecoration(
                                hintText: '01 97 00 00 00'),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FieldGroup(
                          label: 'WhatsApp (facultatif)',
                          child: TextField(
                            controller: _clientWhatsapp,
                            keyboardType: TextInputType.phone,
                            inputFormatters: AppInput.phone,
                            decoration:
                                const InputDecoration(hintText: 'Si différent'),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 13),
                  FieldGroup(
                    label: 'Lieu du chantier',
                    child: TextField(
                      controller: _site,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        hintText: 'Ex. Savè, Ouèdèmè',
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SectionCard(
              title: 'Dates',
              leading: _sectionIcon(Icons.calendar_today_outlined),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  LayoutBuilder(
                    builder:
                        (BuildContext context, BoxConstraints constraints) {
                      final Widget departure = DateField(
                        label: 'Date de départ',
                        requiredField: true,
                        clearable: false,
                        value: _departure,
                        onChanged: (DateTime? value) {
                          if (value != null) {
                            setState(() {
                              _departure = value;
                              _datesError = null;
                            });
                          }
                        },
                      );
                      final Widget back = DateField(
                        label: 'Date de retour prévue',
                        requiredField: true,
                        clearable: false,
                        value: _plannedReturn,
                        onChanged: (DateTime? value) {
                          if (value != null) {
                            setState(() {
                              _plannedReturn = value;
                              _datesError = null;
                            });
                          }
                        },
                      );
                      if (constraints.maxWidth < 430) {
                        return Column(
                          children: <Widget>[
                            departure,
                            const SizedBox(height: 12),
                            back,
                          ],
                        );
                      }
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Expanded(child: departure),
                          const SizedBox(width: 10),
                          Expanded(child: back),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: palette.primaryTint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          Icons.timelapse_rounded,
                          size: 18,
                          color: palette.onPrimaryTint,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Durée du contrat',
                          style: context.texts.bodySmall?.copyWith(
                            color: palette.onPrimaryTint,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          AppDate.durationLabel(_durationDays),
                          style: context.texts.titleLarge?.copyWith(
                            color: palette.onPrimaryTint,
                            fontSize: 18,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 13),
                  LayoutBuilder(
                    builder:
                        (BuildContext context, BoxConstraints constraints) {
                      final Widget slab = DateField(
                        label: 'Date de la dalle (facultatif)',
                        value: _slabDate,
                        placeholder: 'Non renseignée',
                        onChanged: (DateTime? value) => setState(() {
                          _slabDate = value;
                          _datesError = null;
                        }),
                      );
                      final Widget day21 = FieldGroup(
                        label: '21e jour',
                        child: Container(
                          height: 54,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: _slabDate == null
                                ? palette.inputFill
                                : palette.warningTint,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: palette.line),
                          ),
                          alignment: Alignment.centerLeft,
                          child: Text(
                            _slabDate == null
                                ? '–'
                                : AppDate.format(
                                    AppDate.addDays(_slabDate!, 21),
                                  ),
                            style: context.texts.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: _slabDate == null
                                  ? palette.muted
                                  : palette.onWarningTint,
                            ),
                          ),
                        ),
                      );
                      if (constraints.maxWidth < 430) {
                        return Column(
                          children: <Widget>[
                            slab,
                            const SizedBox(height: 12),
                            day21,
                          ],
                        );
                      }
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Expanded(flex: 3, child: slab),
                          const SizedBox(width: 10),
                          Expanded(flex: 2, child: day21),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 13),
                  FieldGroup(
                    label: 'Transport (facultatif)',
                    child: TextField(
                      controller: _transport,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        hintText: 'Aller (locataire) / retour (propriétaire)',
                      ),
                    ),
                  ),
                  if (_type.isQuote) ...<Widget>[
                    const SizedBox(height: 13),
                    DateField(
                      label: 'Valable jusqu\'au',
                      requiredField: true,
                      clearable: false,
                      value: _validUntil,
                      onChanged: (DateTime? value) {
                        if (value != null) {
                          setState(() {
                            _validUntil = value;
                            _datesError = null;
                          });
                        }
                      },
                    ),
                  ],
                  if (_datesError != null) ...<Widget>[
                    const SizedBox(height: 10),
                    InlineError(message: _datesError),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            SectionCard(
              title: 'Lignes',
              subtitle:
                  '${_lines.length} ligne${_lines.length > 1 ? 's' : ''} · ${formatFcfa(_totalAmount)}',
              leading: _sectionIcon(Icons.list_alt_rounded),
              trailing: TextButton.icon(
                onPressed: _addLine,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Ajouter'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (_linesError != null) ...<Widget>[
                    InlineError(message: _linesError),
                  ],
                  if (_lines.isEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 22,
                      ),
                      decoration: BoxDecoration(
                        color: palette.surfaceAlt,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: palette.lineSoft),
                      ),
                      child: Column(
                        children: <Widget>[
                          Icon(
                            Icons.playlist_add_rounded,
                            size: 30,
                            color: palette.muted,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Aucune ligne pour le moment',
                            style: context.texts.titleSmall,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Ajoutez un matériel ou une prestation.',
                            style: context.texts.bodySmall?.copyWith(
                              color: palette.muted,
                            ),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: _addLine,
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: const Text('Ajouter une ligne'),
                          ),
                        ],
                      ),
                    )
                  else
                    for (int i = 0; i < _lines.length; i++) ...<Widget>[
                      if (i > 0) const SizedBox(height: 8),
                      _LineTile(
                        line: _lines[i],
                        problem: _lines[i].materialId == null
                            ? null
                            : problems[_lines[i].materialId],
                        onTap: () => _editExistingLine(_lines[i]),
                        onRemove: () => _removeLine(_lines[i]),
                      ),
                    ],
                  if (_lines.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _addLine,
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Ajouter une ligne'),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            SectionCard(
              title: 'Remise et caution',
              leading: _sectionIcon(Icons.percent_rounded),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: FieldGroup(
                          label: 'Remise (FCFA)',
                          child: TextField(
                            controller: _discount,
                            keyboardType: TextInputType.number,
                            inputFormatters: AppInput.amount,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              hintText: '0',
                              suffixText: 'FCFA',
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FieldGroup(
                          label: 'Caution (FCFA)',
                          child: TextField(
                            controller: _deposit,
                            keyboardType: TextInputType.number,
                            inputFormatters: AppInput.amount,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              hintText: '0',
                              suffixText: 'FCFA',
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'La remise diminue le montant à payer. La caution est une '
                    'information : elle n\'est jamais déduite des totaux.',
                    style: context.texts.bodySmall?.copyWith(
                      color: palette.muted,
                      fontSize: 11.5,
                      height: 1.4,
                    ),
                  ),
                  if (_discountValue > _totalAmount) ...<Widget>[
                    const SizedBox(height: 8),
                    Text(
                      'La remise dépasse le montant total.',
                      style: context.texts.bodySmall?.copyWith(
                        color: palette.danger,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            _TotalsCard(
              total: _totalAmount,
              discount: _discountValue,
              payable: _payableAmount,
              paid: _paidAmount,
              isInvoice: _type.isInvoice,
            ),
            const SizedBox(height: 12),
            SectionCard(
              title: 'Contrat de location',
              subtitle: 'Facultatif, activé pour ce document',
              leading: _sectionIcon(Icons.gavel_rounded),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  AppSwitchRow(
                    title: 'Ajouter le contrat',
                    subtitle:
                        'Le texte apparaît juste sous l\'en-tête du document.',
                    value: _contractEnabled,
                    onChanged: (bool value) =>
                        setState(() => _contractEnabled = value),
                  ),
                  if (_contractEnabled) ...<Widget>[
                    const SizedBox(height: 10),
                    TextField(
                      controller: _contractText,
                      minLines: 5,
                      maxLines: 12,
                      textAlignVertical: TextAlignVertical.top,
                      style: context.texts.bodySmall?.copyWith(
                        height: 1.5,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'Texte du contrat de location',
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Modifiable pour ce document uniquement. Le texte par '
                      'défaut se règle dans les Paramètres.',
                      style: context.texts.bodySmall?.copyWith(
                        color: palette.muted,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            ContactsEditor(
              initial: _contacts,
              onChanged: (List<DocumentContact> contacts) {
                _contacts = contacts;
              },
            ),
            const SizedBox(height: 12),
            SectionCard(
              title: 'Autres informations',
              subtitle: 'Texte libre affiché sur le document',
              leading: _sectionIcon(Icons.sticky_note_2_outlined),
              child: TextField(
                controller: _otherInfo,
                minLines: 2,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText:
                      'Ex. 2 planches découpées à remplacer. Ouvert à toute renégociation.',
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _SaveBar(
        payable: _payableAmount,
        saving: _saving,
        onPreview: _saving ? null : _preview,
        onSave: _saving ? null : _save,
      ),
    );
  }

  Widget _sectionIcon(IconData icon) {
    final AppPalette palette = context.palette;
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: palette.primaryTint,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, size: 20, color: palette.onPrimaryTint),
    );
  }
}

class _LineTile extends StatelessWidget {
  const _LineTile({
    required this.line,
    required this.problem,
    required this.onTap,
    required this.onRemove,
  });

  final DocumentLine line;
  final String? problem;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final bool prestation = line.materialId == null;

    return Material(
      color: palette.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.fromLTRB(11, 10, 6, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: problem == null ? palette.line : palette.danger,
              width: problem == null ? 1 : 1.2,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: palette.primaryTint,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      prestation
                          ? Icons.handyman_outlined
                          : Icons.inventory_2_outlined,
                      size: 18,
                      color: palette.onPrimaryTint,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          line.designation,
                          style: context.texts.titleSmall?.copyWith(
                            fontSize: 13.5,
                          ),
                        ),
                        if ((line.detail ?? '').trim().isNotEmpty)
                          Text(
                            line.detail!.trim(),
                            style: context.texts.bodySmall?.copyWith(
                              color: palette.muted,
                              fontSize: 11,
                            ),
                          ),
                        const SizedBox(height: 5),
                        Wrap(
                          spacing: 5,
                          runSpacing: 4,
                          children: <Widget>[
                            StatusChip(
                              label:
                                  '${line.quantity} × ${line.priceMode.shortLabel}',
                              tone: AppChipTone.neutral,
                              dense: true,
                            ),
                            StatusChip(
                              label: line.periodDisplay,
                              tone: AppChipTone.neutral,
                              dense: true,
                            ),
                            if (line.sold)
                              const StatusChip(
                                label: 'Vendue',
                                tone: AppChipTone.warning,
                                dense: true,
                              ),
                            if (line.returnedQuantity > 0)
                              StatusChip(
                                label: '${line.returnedQuantity} rendu(s)',
                                tone: AppChipTone.success,
                                dense: true,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      Text(
                        formatFcfa(line.amount),
                        style: context.texts.titleSmall?.copyWith(
                          color: palette.primaryDeep,
                          fontSize: 13.5,
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          IconButton(
                            onPressed: onTap,
                            icon: const Icon(Icons.edit_outlined),
                            iconSize: 17,
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(
                              minWidth: 34,
                              minHeight: 34,
                            ),
                            tooltip: 'Modifier',
                          ),
                          IconButton(
                            onPressed: onRemove,
                            icon: const Icon(Icons.close_rounded),
                            iconSize: 18,
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(
                              minWidth: 34,
                              minHeight: 34,
                            ),
                            tooltip: 'Retirer',
                            color: palette.muted,
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
              if (problem != null) ...<Widget>[
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    Icon(
                      Icons.warning_amber_rounded,
                      size: 15,
                      color: palette.danger,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        problem!,
                        style: context.texts.bodySmall?.copyWith(
                          color: palette.danger,
                          fontWeight: FontWeight.w600,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TotalsCard extends StatelessWidget {
  const _TotalsCard({
    required this.total,
    required this.discount,
    required this.payable,
    required this.paid,
    required this.isInvoice,
  });

  final int total;
  final int discount;
  final int payable;
  final int paid;
  final bool isInvoice;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final int balance = payable - paid;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.line),
      ),
      child: Column(
        children: <Widget>[
          _row(context, 'Montant total', formatFcfa(total)),
          const SizedBox(height: 5),
          _row(context, 'Remise', '− ${formatFcfa(discount)}'),
          const SizedBox(height: 9),
          Divider(height: 1, color: palette.lineSoft),
          const SizedBox(height: 9),
          _row(
            context,
            'Montant à payer',
            formatFcfa(payable),
            strong: true,
          ),
          if (isInvoice && paid > 0) ...<Widget>[
            const SizedBox(height: 5),
            _row(context, 'Total payé', formatFcfa(paid)),
          ],
          if (isInvoice) ...<Widget>[
            const SizedBox(height: 9),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
              decoration: BoxDecoration(
                color: palette.primaryTint,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    'Reste à payer',
                    style: context.texts.labelLarge?.copyWith(
                      color: palette.onPrimaryTint,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    formatFcfa(balance),
                    style: context.texts.titleLarge?.copyWith(
                      color: palette.onPrimaryTint,
                      fontSize: 18,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context,
    String label,
    String value, {
    bool strong = false,
  }) {
    final AppPalette palette = context.palette;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Text(
          label,
          style: context.texts.bodyMedium?.copyWith(
            color: strong ? palette.text : palette.muted,
            fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        Text(
          value,
          style: context.texts.bodyMedium?.copyWith(
            fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
            color: strong ? palette.text : palette.muted,
          ),
        ),
      ],
    );
  }
}

class _SaveBar extends StatelessWidget {
  const _SaveBar({
    required this.payable,
    required this.saving,
    required this.onPreview,
    required this.onSave,
  });

  final int payable;
  final bool saving;
  final VoidCallback? onPreview;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(top: BorderSide(color: palette.line)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        'Montant à payer',
                        style: context.texts.bodySmall?.copyWith(
                          color: palette.muted,
                        ),
                      ),
                      Text(
                        formatFcfa(payable),
                        style: context.texts.titleLarge?.copyWith(
                          fontSize: 19,
                          color: palette.primaryDeep,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: OutlinedButton(
                          onPressed: onPreview,
                          child: const Text('Aperçu'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: FilledButton(
                          onPressed: onSave,
                          child: saving
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                  ),
                                )
                              : const Text('Enregistrer'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
