import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/material.dart';
import '../../../widgets/app_sheet.dart';
import '../../../widgets/inline_error.dart';
import '../../../widgets/labeled_field.dart';

Future<RentalMaterial?> showMaterialFormSheet(
  BuildContext context, {
  RentalMaterial? material,
  required int engaged,
}) {
  return showAppSheet<RentalMaterial>(
    context,
    title: material == null ? 'Ajouter un matériel' : 'Modifier le matériel',
    subtitle: material == null
        ? 'Une mesure distincte = un matériel distinct.'
        : material.name,
    child: _MaterialFormSheet(material: material, engaged: engaged),
  );
}

class _MaterialFormSheet extends StatefulWidget {
  const _MaterialFormSheet({this.material, required this.engaged});

  final RentalMaterial? material;
  final int engaged;

  @override
  State<_MaterialFormSheet> createState() => _MaterialFormSheetState();
}

class _MaterialFormSheetState extends State<_MaterialFormSheet> {
  late final TextEditingController _name;
  late final TextEditingController _detail;
  late final TextEditingController _quantity;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.material?.name ?? '');
    _detail = TextEditingController(text: widget.material?.detail ?? '');
    _quantity = TextEditingController(
      text: widget.material == null ? '' : '${widget.material!.totalQuantity}',
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _detail.dispose();
    _quantity.dispose();
    super.dispose();
  }

  int get _total => int.tryParse(_quantity.text) ?? 0;

  void _submit() {
    final String name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Indiquez le nom du matériel.');
      return;
    }
    if (_total < 0) {
      setState(
        () => _error = 'La quantité totale ne peut pas être négative.',
      );
      return;
    }
    if (widget.material != null && _total < widget.engaged) {
      setState(
        () => _error =
            '${widget.engaged} pièce(s) de ce matériel sont déjà sorties ou '
                'vendues. Le total ne peut pas être inférieur.',
      );
      return;
    }

    Navigator.of(context).pop(
      RentalMaterial(
        id: widget.material?.id ?? '',
        name: name,
        detail: _detail.text.trim().isEmpty ? null : _detail.text.trim(),
        totalQuantity: _total,
        createdAt: widget.material?.createdAt ?? DateTime.now(),
        isActive: widget.material?.isActive ?? true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        FieldGroup(
          label: 'Nom du matériel',
          requiredField: true,
          helper: 'Ex. Chandelle 3,20 m · Planche de 30 cm · Brouette',
          child: TextField(
            controller: _name,
            autofocus: widget.material == null,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            decoration: const InputDecoration(
              hintText: 'Nom affiché sur les factures',
            ),
          ),
        ),
        const SizedBox(height: 14),
        FieldGroup(
          label: 'Détail (facultatif)',
          helper: 'Précision affichée en petit sous la désignation.',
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
          label: 'Quantité totale',
          requiredField: true,
          helper: 'Nombre de pièces possédées par l\'entreprise.',
          child: TextField(
            controller: _quantity,
            keyboardType: TextInputType.number,
            inputFormatters: AppInput.amount,
            onChanged: (_) => setState(() => _error = null),
            decoration: const InputDecoration(
              hintText: '0',
              suffixText: 'pièces',
            ),
          ),
        ),
        if (widget.engaged > 0) ...<Widget>[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: palette.warningTint,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  Icons.inventory_2_outlined,
                  size: 18,
                  color: palette.onWarningTint,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${widget.engaged} pièce(s) déjà sorties ou vendues. '
                    'Le total doit rester supérieur ou égal.',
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
                  widget.material == null ? 'Ajouter' : 'Enregistrer',
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
