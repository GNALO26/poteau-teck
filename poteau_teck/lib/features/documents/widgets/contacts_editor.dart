import 'package:collection/collection.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/document_contact.dart';
import '../../../widgets/labeled_field.dart';
import '../../../widgets/section_card.dart';

/// Contacts facultatifs du chantier : maçon, coffreur, transporteur.
class ContactsEditor extends StatefulWidget {
  const ContactsEditor({
    super.key,
    required this.initial,
    required this.onChanged,
  });

  final List<DocumentContact> initial;
  final ValueChanged<List<DocumentContact>> onChanged;

  @override
  State<ContactsEditor> createState() => _ContactsEditorState();
}

class _ContactsEditorState extends State<ContactsEditor> {
  late final Map<String, TextEditingController> _names;
  late final Map<String, TextEditingController> _phones;

  @override
  void initState() {
    super.initState();
    _names = <String, TextEditingController>{};
    _phones = <String, TextEditingController>{};
    for (final String role in DocumentContact.roles) {
      final DocumentContact? contact = widget.initial
          .firstWhereOrNull((DocumentContact item) => item.role == role);
      _names[role] = TextEditingController(text: contact?.name ?? '');
      _phones[role] = TextEditingController(text: contact?.phone ?? '');
    }
  }

  @override
  void dispose() {
    for (final TextEditingController controller in _names.values) {
      controller.dispose();
    }
    for (final TextEditingController controller in _phones.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _emit() {
    widget.onChanged(
      DocumentContact.roles
          .map(
            (String role) => DocumentContact(
              role: role,
              name: _names[role]!.text,
              phone: _phones[role]!.text,
            ),
          )
          .toList(growable: false),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final bool hasData = widget.initial.any(
      (DocumentContact contact) => contact.isNotEmpty,
    );

    return SectionCard(
      padding: EdgeInsets.zero,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: hasData,
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          leading: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: palette.primaryTint,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.engineering_outlined,
              size: 20,
              color: palette.onPrimaryTint,
            ),
          ),
          title: Text(
            'Contacts du chantier',
            style: context.texts.titleMedium?.copyWith(fontSize: 15),
          ),
          subtitle: Text(
            'Facultatif — maçon, coffreur, transporteur',
            style: context.texts.bodySmall?.copyWith(
              color: palette.muted,
              fontSize: 11.5,
            ),
          ),
          children: <Widget>[
            Text(
              'Ces contacts apparaissent sur la facture s\'ils sont remplis.',
              style: context.texts.bodySmall?.copyWith(
                color: palette.muted,
                fontSize: 11.5,
              ),
            ),
            const SizedBox(height: 12),
            for (int i = 0; i < DocumentContact.roles.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Icon(
                    Icons.person_outline_rounded,
                    size: 15,
                    color: palette.primaryDeep,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    DocumentContact.roles[i],
                    style: context.texts.labelMedium?.copyWith(
                      color: palette.text,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    flex: 2,
                    child: FieldGroup(
                      label: 'Nom',
                      child: TextField(
                        controller: _names[DocumentContact.roles[i]],
                        textCapitalization: TextCapitalization.words,
                        onChanged: (_) => _emit(),
                        decoration: const InputDecoration(hintText: 'Nom'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 3,
                    child: FieldGroup(
                      label: 'Téléphone',
                      child: TextField(
                        controller: _phones[DocumentContact.roles[i]],
                        keyboardType: TextInputType.phone,
                        inputFormatters: AppInput.phone,
                        onChanged: (_) => _emit(),
                        decoration:
                            const InputDecoration(hintText: '01 97 00 00 00'),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
