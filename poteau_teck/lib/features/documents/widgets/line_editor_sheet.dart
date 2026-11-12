import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/document_line.dart';
import '../../../data/models/enums.dart';
import '../../../data/models/material.dart';
import '../../../widgets/app_sheet.dart';
import '../../../widgets/inline_error.dart';
import '../../../widgets/labeled_field.dart';
import '../../../widgets/segmented_control.dart';
import '../../../widgets/status_chip.dart';

Future<DocumentLine?> showLineEditorSheet(
  BuildContext context, {
  required List<RentalMaterial> materials,
  required Map<String, int> availability,
  required int contractDays,
  DocumentLine? initial,
  bool isInvoice = true,
}) {
  return showAppSheet<DocumentLine>(
    context,
    title: initial == null ? 'Ajouter une ligne' : 'Modifier la ligne',
    subtitle: isInvoice
        ? 'Le stock sera vérifié à l\'enregistrement.'
        : 'Un devis ne touche jamais au stock.',
    child: _LineEditorSheet(
      materials: materials,
      availability: availability,
      contractDays: contractDays,
      initial: initial,
      isInvoice: isInvoice,
    ),
  );
}

class _LineEditorSheet extends StatefulWidget {
  const _LineEditorSheet({
    required this.materials,
    required this.availability,
    required this.contractDays,
    required this.isInvoice,
    this.initial,
  });

  final List<RentalMaterial> materials;
  final Map<String, int> availability;
  final int contractDays;
  final bool isInvoice;
  final DocumentLine? initial;

  @override
  State<_LineEditorSheet> createState() => _LineEditorSheetState();
}

class _LineEditorSheetState extends State<_LineEditorSheet> {
  final TextEditingController _search = TextEditingController();
  final TextEditingController _designation = TextEditingController();
  final TextEditingController _detail = TextEditingController();
  final TextEditingController _quantity = TextEditingController(text: '1');
  final TextEditingController _price = TextEditingController();
  final TextEditingController _days = TextEditingController();
  final TextEditingController _period = TextEditingController();

  static const Uuid _uuid = Uuid();

  RentalMaterial? _material;
  bool _picking = true;
  bool _prestation = false;
  bool _sold = false;
  PriceMode _mode = PriceMode.day;
  List<LineReturn> _returns = <LineReturn>[];
  String? _error;

  @override
  void initState() {
    super.initState();
    final DocumentLine? initial = widget.initial;
    if (initial != null) {
      _picking = false;
      _prestation = initial.materialId == null;
      _material = widget.materials.firstWhereOrNull(
          (RentalMaterial item) => item.id == initial.materialId);
      _designation.text = initial.designation;
      _detail.text = initial.detail ?? '';
      _quantity.text = '${initial.quantity}';
      _price.text = initial.unitPrice == 0 ? '' : '${initial.unitPrice}';
      _mode = initial.priceMode;
      _days.text = initial.days == 0 ? '' : '${initial.days}';
      _period.text = initial.periodLabel ?? '';
      _sold = initial.sold;
      _returns = initial.returns;
    }
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    _designation.dispose();
    _detail.dispose();
    _quantity.dispose();
    _price.dispose();
    _days.dispose();
    _period.dispose();
    super.dispose();
  }

  int get _qty => int.tryParse(_quantity.text) ?? 0;

  int get _unitPrice => int.tryParse(_price.text) ?? 0;

  int get _dayCount => int.tryParse(_days.text) ?? 0;

  int get _amount => switch (_mode) {
        PriceMode.day => _qty * _unitPrice * _dayCount,
        PriceMode.unit => _qty * _unitPrice,
        PriceMode.fixed => _unitPrice,
      };

  int get _available {
    final String? id = _material?.id;
    if (id == null) return 0;
    return widget.availability[id] ?? 0;
  }

  int get _returnedQuantity =>
      _returns.fold<int>(0, (int sum, LineReturn item) => sum + item.quantity);

  bool get _materialLocked => _returnedQuantity > 0;

  void _selectMaterial(RentalMaterial material) {
    setState(() {
      _picking = false;
      _prestation = false;
      _material = material;
      _designation.text = material.name;
      _detail.text = material.detail ?? '';
      _quantity.text = '1';
      _price.text = '';
      _mode = PriceMode.day;
      _days.text = '${math.max(1, widget.contractDays)}';
      _period.text = '';
      _sold = false;
      _error = null;
    });
  }

  void _selectPrestation() {
    setState(() {
      _picking = false;
      _prestation = true;
      _material = null;
      _designation.text = '';
      _detail.text = '';
      _quantity.text = '1';
      _price.text = '';
      _mode = PriceMode.fixed;
      _days.text = '';
      _period.text = '';
      _sold = false;
      _error = null;
    });
  }

  void _changeMode(PriceMode mode) {
    setState(() {
      _mode = mode;
      if (mode == PriceMode.day) {
        if ((int.tryParse(_days.text) ?? 0) <= 0) {
          _days.text = '${math.max(1, widget.contractDays)}';
        }
        _period.text = '';
      } else {
        if (_period.text.trim().isEmpty) _period.text = '1 mois';
      }
    });
  }

  void _submit() {
    final String designation = _designation.text.trim();
    if (designation.isEmpty) {
      setState(() => _error = 'Indiquez la désignation de la ligne.');
      return;
    }
    if (_qty <= 0) {
      setState(() => _error = 'La quantité doit être au moins 1.');
      return;
    }
    if (_mode == PriceMode.day && _dayCount <= 0) {
      setState(() => _error = 'Indiquez au moins 1 jour de location.');
      return;
    }
    if (_returnedQuantity > 0 && _qty < _returnedQuantity) {
      setState(
        () => _error =
            'La quantité ne peut pas être inférieure aux $_returnedQuantity '
                'pièces déjà rendues.',
      );
      return;
    }
    if (_returnedQuantity > 0 && _sold) {
      setState(
        () => _error =
            'Une ligne avec des retours ne peut pas être marquée vendue.',
      );
      return;
    }

    final DocumentLine line = DocumentLine(
      id: widget.initial?.id.trim().isNotEmpty == true
          ? widget.initial!.id
          : _uuid.v4(),
      materialId: _prestation ? null : _material?.id,
      designation: designation,
      detail: _detail.text.trim().isEmpty ? null : _detail.text.trim(),
      quantity: _qty,
      priceMode: _mode,
      unitPrice: _unitPrice,
      days: _mode == PriceMode.day ? _dayCount : 0,
      periodLabel: _mode == PriceMode.day || _period.text.trim().isEmpty
          ? null
          : _period.text.trim(),
      sold: _prestation ? false : _sold,
      returns: _returns,
    );
    Navigator.of(context).pop(line);
  }

  @override
  Widget build(BuildContext context) {
    if (_picking) return _buildPicker(context);

    final AppPalette palette = context.palette;
    final bool showStockWarning = widget.isInvoice &&
        !_prestation &&
        !_sold &&
        _material != null &&
        _qty > 0 &&
        _qty > _available;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: palette.primaryTint,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: palette.primary,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  _prestation
                      ? Icons.handyman_outlined
                      : Icons.inventory_2_outlined,
                  size: 19,
                  color: Theme.of(context).colorScheme.onPrimary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      _prestation
                          ? 'Prestation libre'
                          : (_material?.name ?? 'Matériel'),
                      style: context.texts.titleSmall?.copyWith(
                        color: palette.onPrimaryTint,
                      ),
                    ),
                    if (!_prestation)
                      Text(
                        'Disponible : $_available'
                        '${_material != null ? ' / ${_material!.totalQuantity}' : ''}',
                        style: context.texts.bodySmall?.copyWith(
                          color: palette.onPrimaryTint.withOpacity(0.85),
                          fontSize: 11.5,
                        ),
                      ),
                  ],
                ),
              ),
              if (!_materialLocked)
                TextButton(
                  onPressed: () => setState(() => _picking = true),
                  style: TextButton.styleFrom(
                    foregroundColor: palette.onPrimaryTint,
                    minimumSize: const Size(0, 38),
                  ),
                  child: const Text('Changer'),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        FieldGroup(
          label: 'Désignation',
          requiredField: true,
          child: TextField(
            controller: _designation,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() => _error = null),
            decoration: const InputDecoration(
              hintText: 'Ex. Chandelle 3,20 m',
            ),
          ),
        ),
        const SizedBox(height: 14),
        FieldGroup(
          label: 'Détail (facultatif)',
          helper: 'Apparaît en petit sous la désignation.',
          child: TextField(
            controller: _detail,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'Ex. 3,20 m / 3,40 m / 4,50 m',
            ),
          ),
        ),
        const SizedBox(height: 14),
        FieldGroup(
          label: 'Mode de prix',
          child: AppSegmented<PriceMode>(
            value: _mode,
            options: const <SegmentOption<PriceMode>>[
              SegmentOption<PriceMode>(
                value: PriceMode.day,
                label: 'Par jour',
              ),
              SegmentOption<PriceMode>(
                value: PriceMode.unit,
                label: 'Unitaire',
              ),
              SegmentOption<PriceMode>(
                value: PriceMode.fixed,
                label: 'Fixe',
              ),
            ],
            onChanged: _changeMode,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              flex: 2,
              child: FieldGroup(
                label: 'Quantité',
                requiredField: true,
                child: TextField(
                  controller: _quantity,
                  keyboardType: TextInputType.number,
                  inputFormatters: AppInput.amount,
                  onChanged: (_) => setState(() => _error = null),
                  decoration: const InputDecoration(hintText: '1'),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 3,
              child: FieldGroup(
                label: _mode.priceFieldLabel,
                requiredField: true,
                child: TextField(
                  controller: _price,
                  keyboardType: TextInputType.number,
                  inputFormatters: AppInput.amount,
                  onChanged: (_) => setState(() => _error = null),
                  decoration: const InputDecoration(
                    hintText: '0',
                    suffixText: 'FCFA',
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (_mode == PriceMode.day)
          FieldGroup(
            label: 'Nombre de jours',
            requiredField: true,
            helper:
                'Durée du contrat : ${widget.contractDays} j. Ajustable pour cette ligne.',
            child: TextField(
              controller: _days,
              keyboardType: TextInputType.number,
              inputFormatters: AppInput.amount,
              onChanged: (_) => setState(() => _error = null),
              decoration: const InputDecoration(hintText: '1'),
            ),
          )
        else
          FieldGroup(
            label: 'Période (texte libre)',
            helper: 'N\'intervient pas dans le calcul des dates.',
            child: TextField(
              controller: _period,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: '1 mois, 15 jours…'),
            ),
          ),
        if (!_prestation) ...<Widget>[
          const SizedBox(height: 8),
          AppSwitchRow(
            title: 'Ligne vendue',
            subtitle:
                'Sort définitivement du stock, aucun retour attendu. La quantité compte toujours.',
            value: _sold,
            onChanged: (bool value) => setState(() => _sold = value),
            icon: Icons.sell_outlined,
          ),
        ],
        if (_returnedQuantity > 0) ...<Widget>[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: palette.warningTint,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  Icons.assignment_return_outlined,
                  size: 18,
                  color: palette.onWarningTint,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '$_returnedQuantity pièce(s) déjà rendue(s) sur cette ligne. '
                    'La quantité ne peut pas passer en dessous.',
                    style: context.texts.bodySmall?.copyWith(
                      color: palette.onWarningTint,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (showStockWarning) ...<Widget>[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: palette.dangerTint,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  Icons.warning_amber_rounded,
                  size: 18,
                  color: palette.onDangerTint,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Il ne reste que $_available '
                    '${_material?.name.toLowerCase() ?? 'pièces'} disponibles. '
                    'L\'enregistrement sera bloqué si le stock est dépassé.',
                    style: context.texts.bodySmall?.copyWith(
                      color: palette.onDangerTint,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: palette.surfaceAlt,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: palette.lineSoft),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Montant de la ligne',
                  style: context.texts.bodyMedium?.copyWith(
                    color: palette.muted,
                  ),
                ),
              ),
              Text(
                formatFcfa(_amount),
                style: context.texts.titleLarge?.copyWith(
                  color: palette.primaryDeep,
                  fontSize: 20,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        InlineError(message: _error),
        Row(
          children: <Widget>[
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Annuler'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: FilledButton(
                onPressed: _submit,
                child: Text(
                  widget.initial == null ? 'Ajouter la ligne' : 'Enregistrer',
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPicker(BuildContext context) {
    final AppPalette palette = context.palette;
    final String query = _search.text.trim().toLowerCase();
    final List<RentalMaterial> filtered =
        widget.materials.where((RentalMaterial material) {
      return query.isEmpty ||
          material.name.toLowerCase().contains(query) ||
          (material.detail ?? '').toLowerCase().contains(query);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TextField(
          controller: _search,
          decoration: const InputDecoration(
            hintText: 'Rechercher un matériel…',
            prefixIcon: Icon(Icons.search_rounded),
          ),
        ),
        const SizedBox(height: 12),
        Material(
          color: palette.surfaceAlt,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: _selectPrestation,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: palette.primaryTint,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      Icons.handyman_outlined,
                      size: 19,
                      color: palette.onPrimaryTint,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Prestation libre',
                          style: context.texts.titleSmall,
                        ),
                        Text(
                          'Travail réalisé par l\'entreprise',
                          style: context.texts.bodySmall?.copyWith(
                            color: palette.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.add_rounded,
                    color: palette.primary,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (widget.materials.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              'Aucun matériel enregistré. Ajoutez-en depuis l\'onglet Matériels.',
              textAlign: TextAlign.center,
              style: context.texts.bodyMedium?.copyWith(
                color: palette.muted,
              ),
            ),
          )
        else if (filtered.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              'Aucun matériel ne correspond à cette recherche.',
              textAlign: TextAlign.center,
              style: context.texts.bodyMedium?.copyWith(
                color: palette.muted,
              ),
            ),
          )
        else
          for (final RentalMaterial material in filtered)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _MaterialTile(
                material: material,
                available: widget.availability[material.id] ?? 0,
                onTap: () => _selectMaterial(material),
              ),
            ),
      ],
    );
  }
}

class _MaterialTile extends StatelessWidget {
  const _MaterialTile({
    required this.material,
    required this.available,
    required this.onTap,
  });

  final RentalMaterial material;
  final int available;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final StatusChip availabilityChip;
    if (available <= 0) {
      availabilityChip = const StatusChip(
        label: '0 dispo',
        tone: AppChipTone.danger,
        dense: true,
      );
    } else if (available <= math.max(1, material.totalQuantity ~/ 4)) {
      availabilityChip = StatusChip(
        label: '$available dispo',
        tone: AppChipTone.warning,
        dense: true,
      );
    } else {
      availabilityChip = StatusChip(
        label: '$available dispo',
        tone: AppChipTone.success,
        dense: true,
      );
    }

    return Semantics(
      container: true,
      button: true,
      label:
          "${material.name}. ${material.detail ?? ''} Total ${material.totalQuantity}. $available disponibles.",
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: palette.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: palette.line),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(material.name, style: context.texts.titleSmall),
                      if ((material.detail ?? '').trim().isNotEmpty)
                        Text(
                          material.detail!.trim(),
                          style: context.texts.bodySmall?.copyWith(
                            color: palette.muted,
                            fontSize: 11.5,
                          ),
                        ),
                      const SizedBox(height: 2),
                      Text(
                        'Total : ${material.totalQuantity}',
                        style: context.texts.bodySmall?.copyWith(
                          color: palette.muted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                availabilityChip,
                const SizedBox(width: 6),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: palette.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
