import 'package:flutter/material.dart';

import '../../../core/utils/formatters.dart';
import '../../../data/models/client.dart';
import '../../../data/models/enums.dart';
import '../../../widgets/app_sheet.dart';
import '../../../widgets/inline_error.dart';
import '../../../widgets/labeled_field.dart';
import '../../../widgets/segmented_control.dart';

Future<Client?> showClientFormSheet(
  BuildContext context, {
  Client? client,
}) {
  return showAppSheet<Client>(
    context,
    title: client == null ? 'Nouveau client' : 'Modifier le client',
    subtitle: client?.displayName,
    child: _ClientFormSheet(client: client),
  );
}

class _ClientFormSheet extends StatefulWidget {
  const _ClientFormSheet({this.client});

  final Client? client;

  @override
  State<_ClientFormSheet> createState() => _ClientFormSheetState();
}

class _ClientFormSheetState extends State<_ClientFormSheet> {
  late final TextEditingController _name;
  late final TextEditingController _ifu;
  late final TextEditingController _phone;
  late final TextEditingController _whatsapp;
  late ClientType _type;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.client?.name ?? '');
    _ifu = TextEditingController(text: widget.client?.ifu ?? '');
    _phone = TextEditingController(text: widget.client?.phone ?? '');
    _whatsapp = TextEditingController(text: widget.client?.whatsapp ?? '');
    _type = widget.client?.type ?? ClientType.individual;
  }

  @override
  void dispose() {
    _name.dispose();
    _ifu.dispose();
    _phone.dispose();
    _whatsapp.dispose();
    super.dispose();
  }

  void _submit() {
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'Indiquez le nom du client.');
      return;
    }
    Navigator.of(context).pop(
      Client(
        id: widget.client?.id ?? '',
        type: _type,
        name: _name.text.trim(),
        ifu: _ifu.text.trim().isEmpty ? null : _ifu.text.trim(),
        phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
        whatsapp: _whatsapp.text.trim().isEmpty ? null : _whatsapp.text.trim(),
        createdAt: widget.client?.createdAt ?? DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        FieldGroup(
          label: 'Nom',
          requiredField: true,
          child: TextField(
            controller: _name,
            autofocus: widget.client == null,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            decoration: const InputDecoration(
              hintText: 'Particulier ou entreprise',
            ),
          ),
        ),
        const SizedBox(height: 14),
        FieldGroup(
          label: 'Type de client',
          child: AppSegmented<ClientType>(
            value: _type,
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
            onChanged: (ClientType value) => setState(() => _type = value),
          ),
        ),
        if (_type == ClientType.company) ...<Widget>[
          const SizedBox(height: 14),
          FieldGroup(
            label: 'IFU (facultatif)',
            child: TextField(
              controller: _ifu,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(hintText: 'Numéro IFU'),
            ),
          ),
        ],
        const SizedBox(height: 14),
        FieldGroup(
          label: 'Téléphone',
          child: TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            inputFormatters: AppInput.phone,
            decoration: const InputDecoration(hintText: '01 97 00 00 00'),
          ),
        ),
        const SizedBox(height: 14),
        FieldGroup(
          label: 'WhatsApp (facultatif)',
          helper: 'Si différent du téléphone.',
          child: TextField(
            controller: _whatsapp,
            keyboardType: TextInputType.phone,
            inputFormatters: AppInput.phone,
            decoration: const InputDecoration(hintText: 'Numéro WhatsApp'),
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
                    widget.client == null ? 'Créer le client' : 'Enregistrer'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
