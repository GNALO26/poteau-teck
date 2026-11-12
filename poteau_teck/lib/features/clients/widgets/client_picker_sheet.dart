import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/client.dart';
import '../../../data/models/enums.dart';
import '../../../providers/clients_provider.dart';
import '../../../widgets/app_sheet.dart';
import '../../../widgets/empty_state.dart';
import '../../../widgets/status_chip.dart';

Future<Client?> showClientPicker(BuildContext context) {
  return showAppSheet<Client>(
    context,
    title: 'Carnet clients',
    subtitle: 'Choisir un client existant',
    child: const _ClientPickerBody(),
  );
}

class _ClientPickerBody extends ConsumerStatefulWidget {
  const _ClientPickerBody();

  @override
  ConsumerState<_ClientPickerBody> createState() => _ClientPickerBodyState();
}

class _ClientPickerBodyState extends ConsumerState<_ClientPickerBody> {
  final TextEditingController _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final AsyncValue<List<Client>> async = ref.watch(clientsAsyncProvider);
    final String query = _search.text.trim().toLowerCase();
    final List<Client> clients =
        (async.valueOrNull ?? const <Client>[]).where((Client client) {
      return query.isEmpty ||
          client.name.toLowerCase().contains(query) ||
          (client.phone ?? '').contains(query) ||
          (client.whatsapp ?? '').contains(query) ||
          (client.ifu ?? '').contains(query);
    }).toList();

    if (async.isLoading && clients.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (async.valueOrNull?.isEmpty ?? true) {
      return const EmptyState(
        icon: Icons.people_outline_rounded,
        title: 'Aucun client enregistré',
        message:
            'Saisissez simplement le nom et le téléphone dans le formulaire : '
            'la fiche client sera créée automatiquement.',
        compact: true,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TextField(
          controller: _search,
          decoration: const InputDecoration(
            hintText: 'Rechercher un client…',
            prefixIcon: Icon(Icons.search_rounded),
          ),
        ),
        const SizedBox(height: 12),
        if (clients.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 26),
            child: Text(
              'Aucun client ne correspond à cette recherche.',
              textAlign: TextAlign.center,
              style: context.texts.bodyMedium?.copyWith(
                color: palette.muted,
              ),
            ),
          )
        else
          for (final Client client in clients)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: palette.surface,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  onTap: () => Navigator.of(context).pop(client),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: palette.line),
                    ),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: palette.primaryTint,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            client.name.trim().isEmpty
                                ? '?'
                                : client.name.trim()[0].toUpperCase(),
                            style: context.texts.titleMedium?.copyWith(
                              color: palette.onPrimaryTint,
                            ),
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                client.displayName,
                                style: context.texts.titleSmall,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                <String>[
                                  client.type.label,
                                  if ((client.phone ?? '').trim().isNotEmpty)
                                    client.phone!.trim(),
                                ].join(' · '),
                                style: context.texts.bodySmall?.copyWith(
                                  color: palette.muted,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        const StatusChip(
                          label: 'Choisir',
                          tone: AppChipTone.primary,
                          dense: true,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
      ],
    );
  }
}
