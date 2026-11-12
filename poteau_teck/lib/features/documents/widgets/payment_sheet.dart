import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/rental_document.dart';
import '../../../widgets/app_sheet.dart';
import '../../../widgets/inline_error.dart';
import '../../../widgets/labeled_field.dart';

class PaymentDraft {
  const PaymentDraft({required this.amount, required this.date});

  final int amount;
  final DateTime date;
}

Future<PaymentDraft?> showPaymentSheet(
  BuildContext context, {
  required RentalDocument document,
}) {
  return showAppSheet<PaymentDraft>(
    context,
    title: 'Enregistrer un paiement',
    subtitle: '${document.number} · Reste ${formatFcfa(document.balanceDue)}',
    child: _PaymentSheet(document: document),
  );
}

class _PaymentSheet extends StatefulWidget {
  const _PaymentSheet({required this.document});

  final RentalDocument document;

  @override
  State<_PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<_PaymentSheet> {
  final TextEditingController _amount = TextEditingController();
  DateTime _date = AppDate.today();
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  int get _value => int.tryParse(_amount.text) ?? 0;

  void _submit() {
    if (_value <= 0) {
      setState(() => _error = 'Saisissez un montant supérieur à zéro.');
      return;
    }
    if (_value > widget.document.balanceDue) {
      setState(
        () => _error = 'Le montant dépasse le reste à payer '
            '(${formatFcfa(widget.document.balanceDue)}).',
      );
      return;
    }
    Navigator.of(context).pop(PaymentDraft(amount: _value, date: _date));
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final int balance = widget.document.balanceDue;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: palette.primaryTint,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: <Widget>[
              Icon(
                Icons.account_balance_wallet_outlined,
                color: palette.onPrimaryTint,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Reste à payer',
                  style: context.texts.bodyMedium?.copyWith(
                    color: palette.onPrimaryTint,
                  ),
                ),
              ),
              Text(
                formatFcfa(balance),
                style: context.texts.titleLarge?.copyWith(
                  color: palette.onPrimaryTint,
                  fontSize: 21,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        FieldGroup(
          label: 'Montant reçu (FCFA)',
          requiredField: true,
          trailing: TextButton(
            onPressed: () {
              setState(() => _amount.text = '$balance');
            },
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 30),
              padding: const EdgeInsets.symmetric(horizontal: 6),
            ),
            child: const Text('Tout payer'),
          ),
          child: TextField(
            controller: _amount,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: AppInput.amount,
            onChanged: (_) => setState(() => _error = null),
            style: context.texts.headlineSmall,
            decoration: const InputDecoration(
              hintText: '0',
              suffixText: 'FCFA',
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Paiement partiel accepté. La facture reste ouverte tant que le '
          'reste n\'est pas à zéro.',
          style: context.texts.bodySmall?.copyWith(
            color: palette.muted,
            fontSize: 11.5,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 16),
        DateField(
          label: 'Date du paiement',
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
                child: const Text('Enregistrer le paiement'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
