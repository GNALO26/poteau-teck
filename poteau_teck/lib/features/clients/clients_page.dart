import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/contact_utils.dart';
import '../../core/utils/currency.dart';
import '../../core/utils/result.dart';
import '../../data/models/client.dart';
import '../../data/models/enums.dart';
import '../../data/models/rental_document.dart';
import '../../providers/app_providers.dart';
import '../../widgets/adaptive_grid.dart';
import '../../widgets/app_dialogs.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/page_frame.dart';
import '../../widgets/section_card.dart';
import '../../widgets/status_chip.dart';
import 'widgets/client_form_sheet.dart';

class ClientsPage extends ConsumerStatefulWidget {
  const ClientsPage({super.key});

  @override
  ConsumerState<ClientsPage> createState() => _ClientsPageState();
}

class _ClientsPageState extends ConsumerState<ClientsPage> {
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final AsyncValue<List<Client>> async = ref.watch(clientsAsyncProvider);
    final List<Client> clients = async.valueOrNull ?? const <Client>[];
    final List<RentalDocument> documents = ref.watch(documentsProvider);
    final String query = _search.text.trim().toLowerCase();

    final List<Client> visible = clients.where((Client client) {
      return query.isEmpty ||
          client.name.toLowerCase().contains(query) ||
          (client.phone ?? '').contains(query) ||
          (client.whatsapp ?? '').contains(query) ||
          (client.ifu ?? '').contains(query);
    }).toList();

    return PageFrame(
      maxWidth: 1180,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: palette.primaryTint,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  Icons.people_alt_outlined,
                  size: 22,
                  color: palette.onPrimaryTint,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${clients.length} client${clients.length > 1 ? 's' : ''} '
                    'dans le carnet',
                    style: context.texts.titleSmall?.copyWith(
                      color: palette.onPrimaryTint,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => _openForm(),
                  icon: const Icon(Icons.add_circle_outline_rounded),
                  color: palette.onPrimaryTint,
                  tooltip: 'Nouveau client',
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: 'Rechercher un client…',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: 12),
          if (async.isLoading && clients.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (clients.isEmpty)
            SectionCard(
              child: EmptyState(
                icon: Icons.people_outline_rounded,
                title: 'Aucun client',
                message:
                    'Ajoutez un client, ou saisissez simplement son nom sur un document : '
                    'la fiche sera créée automatiquement.',
                actionLabel: 'Créer un client',
                onAction: () => _openForm(),
              ),
            )
          else if (visible.isEmpty)
            SectionCard(
              child: EmptyState(
                icon: Icons.search_off_rounded,
                title: 'Aucun résultat',
                message: 'Aucun client ne correspond à cette recherche.',
                compact: true,
              ),
            )
          else
            AdaptiveGrid(
              minItemWidth: 370,
              maxColumns: 2,
              children: <Widget>[
                for (final Client client in visible)
                  _ClientCard(
                    client: client,
                    documents: documents
                        .where(
                          (RentalDocument document) =>
                              document.clientId == client.id,
                        )
                        .toList(),
                    onEdit: () => _openForm(client: client),
                    onCall: () => _call(client),
                    onWhatsApp: () => _whatsApp(client),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Future<void> _openForm({Client? client}) async {
    final Client? draft = await showClientFormSheet(context, client: client);
    if (draft == null || !mounted) return;

    final Result<Client> result = await ref.read(clientServiceProvider).save(
          draft,
          isNew: client == null,
        );
    if (!mounted) return;

    switch (result) {
      case Ok<Client>():
        showAppSnackBar(
          context,
          client == null ? 'Client créé.' : 'Client modifié.',
          isSuccess: true,
        );
      case Err<Client>(:final String message):
        showAppSnackBar(context, message, isError: true);
    }
  }

  Future<void> _call(Client client) async {
    final bool opened = await ContactLinks.openPhone(client.preferredPhone);
    if (!opened && mounted) {
      showAppSnackBar(
        context,
        'Aucun numéro ou appel indisponible.',
        isError: true,
      );
    }
  }

  Future<void> _whatsApp(Client client) async {
    final String? phone = (client.whatsapp ?? '').trim().isNotEmpty
        ? client.whatsapp
        : client.phone;
    final bool opened = await ContactLinks.openWhatsApp(phone);
    if (!opened && mounted) {
      showAppSnackBar(
        context,
        'Aucun numéro WhatsApp ou application indisponible.',
        isError: true,
      );
    }
  }
}

class _ClientCard extends StatelessWidget {
  const _ClientCard({
    required this.client,
    required this.documents,
    required this.onEdit,
    required this.onCall,
    required this.onWhatsApp,
  });

  final Client client;
  final List<RentalDocument> documents;
  final VoidCallback onEdit;
  final VoidCallback onCall;
  final VoidCallback onWhatsApp;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final int openInvoices = documents
        .where(
          (RentalDocument document) => document.isInvoice && document.isOpen,
        )
        .length;
    final int outstanding = documents
        .where(
          (RentalDocument document) => document.isInvoice && document.isOpen,
        )
        .fold<int>(
          0,
          (int sum, RentalDocument document) =>
              sum + (document.balanceDue > 0 ? document.balanceDue : 0),
        );

    final String phone = (client.phone ?? '').trim().isNotEmpty
        ? client.phone!.trim()
        : (client.whatsapp ?? '').trim();

    return SectionCard(
      onTap: onEdit,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: palette.primaryTint,
                  borderRadius: BorderRadius.circular(13),
                ),
                alignment: Alignment.center,
                child: Text(
                  client.name.trim().isEmpty
                      ? '?'
                      : client.name.trim()[0].toUpperCase(),
                  style: context.texts.titleMedium?.copyWith(
                    color: palette.onPrimaryTint,
                    fontSize: 17,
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
                      style: context.texts.titleSmall?.copyWith(fontSize: 14.5),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Wrap(
                      spacing: 5,
                      runSpacing: 3,
                      children: <Widget>[
                        StatusChip(
                          label: client.type.label,
                          tone: AppChipTone.neutral,
                          dense: true,
                        ),
                        if ((client.ifu ?? '').trim().isNotEmpty)
                          StatusChip(
                            label: 'IFU ${client.ifu!.trim()}',
                            tone: AppChipTone.neutral,
                            dense: true,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined),
                iconSize: 19,
                visualDensity: VisualDensity.compact,
                tooltip: 'Modifier',
              ),
            ],
          ),
          if (phone.isNotEmpty) ...<Widget>[
            const SizedBox(height: 7),
            Row(
              children: <Widget>[
                Icon(Icons.phone_outlined, size: 14, color: palette.muted),
                const SizedBox(width: 5),
                Text(
                  phone,
                  style: context.texts.bodySmall?.copyWith(
                    color: palette.muted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 7),
          Text(
            '${documents.length} document${documents.length > 1 ? 's' : ''}'
            '${openInvoices > 0 ? ' · $openInvoices en cours' : ''}'
            '${outstanding > 0 ? ' · ${formatFcfa(outstanding)} à recevoir' : ''}',
            style: context.texts.bodySmall?.copyWith(
              color: outstanding > 0 ? palette.primaryDeep : palette.muted,
              fontWeight: outstanding > 0 ? FontWeight.w700 : FontWeight.w500,
              fontSize: 11.5,
            ),
          ),
          const SizedBox(height: 11),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: phone.isEmpty ? null : onCall,
                  icon: const Icon(Icons.call_outlined, size: 17),
                  label: const Text('Appeler'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 42),
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: phone.isEmpty ? null : onWhatsApp,
                  icon: const Icon(Icons.chat_bubble_outline_rounded, size: 17),
                  label: const Text('WhatsApp'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 42),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
