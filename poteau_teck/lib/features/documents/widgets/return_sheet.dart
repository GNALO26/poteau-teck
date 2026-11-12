import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/document_line.dart';
import '../../../data/models/rental_document.dart';
import '../../../widgets/app_sheet.dart';
import '../../../widgets/inline_error.dart';
import '../../../widgets/labeled_field.dart';

class ReturnDraft {
  const ReturnDraft({
    required this.lineId,
    required this.quantity,
    required this.date,
  });

  final String lineId;
  final int quantity;
  final DateTime date;
}

Future<ReturnDraft?> showReturnSheet(
  BuildContext context, {
  required RentalDocument document,
}) {
  return showAppSheet<ReturnDraft>(
    context,
    title: 'Enregistrer un retour',
    subtitle:
        '${document.unreturnedPieces} pièce(s) encore à rendre sur ${document.number}',
    child: _ReturnSheet(document: document),
  );
}

class _ReturnSheet extends StatefulWidget {
  const _ReturnSheet({required this.document});

  final RentalDocument document;

  @override
  State<_ReturnSheet> createState() => _ReturnSheetState();
}

class _ReturnSheetState extends State<_ReturnSheet> {
  final TextEditingController _quantity = TextEditingController();
  String? _selectedId;
  DateTime _date = AppDate.today();
  String? _error;

  List<DocumentLine> get _lines => widget.document.unreturnedLines;

  @override
  void initState() {
    super.initState();
    if (_lines.isNotEmpty) {
      _selectedId = _lines.first.id;
      _quantity.text = '${_lines.first.remainingQuantity}';
    }
  }

  @override
  void dispose() {
    _quantity.dispose();
    super.dispose();
  }

  DocumentLine? get _selectedLine {
    for (final DocumentLine line in _lines) {
      if (line.id == _selectedId) return line;
    }
    return null;
  }

  int get _value => int.tryParse(_quantity.text) ?? 0;

  void _submit() {
    final DocumentLine? line = _selectedLine;
    if (line == null) {
      setState(() => _error = 'Choisissez un matériel.');
      return;
    }
    if (_value <= 0) {
      setState(
        () => _error = 'Saisissez une quantité supérieure à zéro.',
      );
      return;
    }
    if (_value > line.remainingQuantity) {
      setState(
        () => _error = 'Il ne reste que ${line.remainingQuantity} '
            '${line.designation.toLowerCase()} à rendre.',
      );
      return;
    }
    Navigator.of(context).pop(
      ReturnDraft(lineId: line.id, quantity: _value, date: _date),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    if (_lines.isEmpty) {
      return Column(
        children: <Widget>[
          Icon(
            Icons.check_circle_outline_rounded,
            size: 40,
            color: palette.primary,
          ),
          const SizedBox(height: 12),
          Text(
            'Tout le matériel est déjà rendu.',
            style: context.texts.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Fermer'),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          'Matériel rendu',
          style: context.texts.labelMedium?.copyWith(
            color: palette.muted,
            fontSize: 12.5,
          ),
        ),
        const SizedBox(height: 8),
        for (final DocumentLine line in _lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _ReturnLineTile(
              line: line,
              selected: line.id == _selectedId,
              onTap: () {
                setState(() {
                  _selectedId = line.id;
                  _quantity.text = '${line.remainingQuantity}';
                  _error = null;
                });
              },
            ),
          ),
        const SizedBox(height: 8),
        FieldGroup(
          label: 'Quantité rendue',
          requiredField: true,
          helper:
              'Reste ${_selectedLine?.remainingQuantity ?? 0} pour cette ligne.',
          child: TextField(
            controller: _quantity,
            keyboardType: TextInputType.number,
            inputFormatters: AppInput.amount,
            onChanged: (_) => setState(() => _error = null),
            decoration: InputDecoration(
              hintText: '0',
              suffixIcon: TextButton(
                onPressed: _selectedLine == null
                    ? null
                    : () {
                        setState(
                          () => _quantity.text =
                              '${_selectedLine!.remainingQuantity}',
                        );
                      },
                child: const Text('Tout'),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        DateField(
          label: 'Date du retour',
          requiredField: true,
          clearable: false,
          value: _date,
          lastDate: AppDate.today(),
          onChanged: (DateTime? value) {
            if (value != null) setState(() => _date = value);
          },
        ),
        const SizedBox(height: 18),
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
                child: const Text('Enregistrer le retour'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ReturnLineTile extends StatelessWidget {
  const _ReturnLineTile({
    required this.line,
    required this.selected,
    required this.onTap,
  });

  final DocumentLine line;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Material(
      color: selected ? palette.primaryTint : palette.surface,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: selected ? palette.primary : palette.line,
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Row(
            children: <Widget>[
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: selected ? palette.primary : palette.muted,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      line.designation,
                      style: context.texts.titleSmall?.copyWith(
                        color: selected ? palette.onPrimaryTint : palette.text,
                      ),
                    ),
                    Text(
                      '${line.returnedQuantity} rendu(s) · '
                      '${line.remainingQuantity} restant(s)',
                      style: context.texts.bodySmall?.copyWith(
                        color: selected
                            ? palette.onPrimaryTint.withOpacity(0.8)
                            : palette.muted,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
