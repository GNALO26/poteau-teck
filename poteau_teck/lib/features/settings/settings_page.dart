import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/config/sync_config.dart';
import '../../core/constants.dart';
import '../../data/sync/sync_models.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/company_settings.dart';
import '../../providers/app_providers.dart';
import '../../widgets/app_dialogs.dart';
import '../../widgets/brand_mark.dart';
import '../../widgets/labeled_field.dart';
import '../../widgets/page_frame.dart';
import '../../widgets/section_card.dart';
import '../../widgets/segmented_control.dart';
import '../../widgets/status_chip.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  late final TextEditingController _name;
  late final TextEditingController _activities;
  late final TextEditingController _address;
  late final TextEditingController _phone1;
  late final TextEditingController _phone2;
  late final TextEditingController _email;
  late final TextEditingController _rccm;
  late final TextEditingController _ifu;
  late final TextEditingController _footer;
  late final TextEditingController _contract;
  late final TextEditingController _ownerName;
  late final TextEditingController _employeeName;

  Uint8List? _logoBytes;
  String? _logoFileName;
  bool _logoRemoved = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final CompanySettings settings = ref.read(settingsProvider);
    _name = TextEditingController(text: settings.name);
    _activities = TextEditingController(text: settings.activities);
    _address = TextEditingController(text: settings.address);
    _phone1 = TextEditingController(text: settings.phone1);
    _phone2 = TextEditingController(text: settings.phone2);
    _email = TextEditingController(text: settings.email);
    _rccm = TextEditingController(text: settings.rccm);
    _ifu = TextEditingController(text: settings.ifu);
    _footer = TextEditingController(text: settings.footerText);
    _contract = TextEditingController(text: settings.contractText);
    _ownerName = TextEditingController(text: settings.ownerDisplayName);
    _employeeName = TextEditingController(text: settings.employeeDisplayName);
    _logoBytes = settings.logoBytes;
    _logoFileName = settings.logoFileName;
  }

  @override
  void dispose() {
    _name.dispose();
    _activities.dispose();
    _address.dispose();
    _phone1.dispose();
    _phone2.dispose();
    _email.dispose();
    _rccm.dispose();
    _ifu.dispose();
    _footer.dispose();
    _contract.dispose();
    _ownerName.dispose();
    _employeeName.dispose();
    super.dispose();
  }

  Future<void> _pickLogo() async {
    try {
      final FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const <String>['png', 'jpg', 'jpeg'],
        withData: true,
        allowMultiple: false,
      );
      if (result == null || result.files.isEmpty) return;
      final PlatformFile file = result.files.single;
      final Uint8List? bytes = file.bytes;
      if (bytes == null || bytes.isEmpty) {
        if (!mounted) return;
        showAppSnackBar(
          context,
          'Impossible de lire cette image.',
          isError: true,
        );
        return;
      }
      if (bytes.length > 1500000) {
        if (!mounted) return;
        showAppSnackBar(
          context,
          'Image trop volumineuse : 1,5 Mo maximum.',
          isError: true,
        );
        return;
      }
      setState(() {
        _logoBytes = bytes;
        _logoFileName = file.name;
        _logoRemoved = false;
      });
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        'Sélection d\'image indisponible sur cet appareil.',
        isError: true,
      );
    }
  }

  void _removeLogo() {
    setState(() {
      _logoBytes = null;
      _logoFileName = null;
      _logoRemoved = true;
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_name.text.trim().isEmpty) {
      showAppSnackBar(
        context,
        'Le nom de l\'entreprise est obligatoire.',
        isError: true,
      );
      return;
    }
    final String? emailError = AppValidators.email(_email.text);
    if (emailError != null) {
      showAppSnackBar(context, emailError, isError: true);
      return;
    }

    setState(() => _saving = true);
    final CompanySettings current = ref.read(settingsProvider);
    final CompanySettings updated = current.copyWith(
      name: _name.text.trim(),
      activities: _activities.text.trim(),
      address: _address.text.trim(),
      phone1: _phone1.text.trim(),
      phone2: _phone2.text.trim(),
      email: _email.text.trim(),
      rccm: _rccm.text.trim(),
      ifu: _ifu.text.trim(),
      footerText: _footer.text.trim(),
      contractText: _contract.text.trim(),
      ownerName: _ownerName.text.trim(),
      employeeName: _employeeName.text.trim(),
      logoBytes: _logoBytes,
      logoFileName: _logoFileName,
      clearLogo: _logoRemoved || _logoBytes == null,
      updatedAt: DateTime.now(),
    );

    try {
      await ref.read(settingsRepositoryProvider).save(updated);
      if (!mounted) return;
      setState(() {
        _saving = false;
        _logoRemoved = false;
      });
      showAppSnackBar(context, 'Paramètres enregistrés.', isSuccess: true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnackBar(
        context,
        'Enregistrement impossible. Réessayez.',
        isError: true,
      );
    }
  }

  Future<void> _logout() async {
    final bool confirmed = await showConfirmDialog(
      context,
      title: 'Se déconnecter ?',
      message: 'Votre code sera demandé à la prochaine ouverture.',
      confirmLabel: 'Se déconnecter',
      danger: true,
      icon: Icons.logout_rounded,
    );
    if (!confirmed || !mounted) return;
    final GoRouter router = GoRouter.of(context);
    ref.read(authProvider.notifier).logout();
    router.go(AppRoutes.login);
  }

  Widget _syncCard(BuildContext context, WidgetRef ref) {
    final AppPalette palette = context.palette;
    final SyncStatus sync = ref.watch(syncProvider);
    final String? deviceId = ref.watch(syncDeviceIdProvider).valueOrNull;

    final String lastSync = sync.lastSyncAt == null
        ? 'Jamais synchronisé'
        : 'Synchronisé le '
            '${DateFormat('dd/MM/yyyy à HH:mm', 'fr_FR').format(sync.lastSyncAt!)}';

    final AppChipTone tone = !sync.enabled
        ? AppChipTone.neutral
        : sync.error != null
            ? AppChipTone.danger
            : sync.needsLogin
                ? AppChipTone.warning
                : sync.pending > 0
                    ? AppChipTone.warning
                    : AppChipTone.success;

    final String label = !sync.enabled
        ? 'Local'
        : sync.busy
            ? 'Synchronisation'
            : sync.error != null
                ? 'Erreur'
                : sync.needsLogin
                    ? 'Connexion requise'
                    : sync.pending > 0
                        ? '${sync.pending} en attente'
                        : 'À jour';

    return SectionCard(
      title: 'Synchronisation',
      leading: Icon(
        sync.enabled ? Icons.cloud_sync_outlined : Icons.cloud_off_outlined,
        size: 21,
      ),
      trailing: StatusChip(label: label, tone: tone, dense: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            sync.enabled
                ? 'Les données sont sauvegardées sur le serveur et partagées '
                    'entre les appareils autorisés.'
                : 'Mode local : aucune synchronisation configurée. Les données '
                    'restent uniquement sur cet appareil.',
            style: context.texts.bodySmall?.copyWith(
              color: palette.muted,
              height: 1.45,
            ),
          ),
          if (sync.enabled) ...<Widget>[
            const SizedBox(height: 12),
            _InfoRow(
              icon: Icons.sync_rounded,
              title: lastSync,
              subtitle: sync.busy
                  ? 'Synchronisation en cours…'
                  : '${sync.pending} opération(s) en attente · '
                      '${sync.conflicts} conflit(s)',
            ),
            const SizedBox(height: 11),
            _InfoRow(
              icon: Icons.devices_rounded,
              title: deviceId == null
                  ? 'Appareil'
                  : 'Appareil ${deviceId.substring(0, 8)}',
              subtitle: SyncConfig.baseUrl,
            ),
            if (sync.needsLogin) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                'Connectez-vous à internet avec votre code pour activer la '
                'synchronisation sur cet appareil.',
                style: context.texts.bodySmall?.copyWith(
                  color: palette.warning,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (sync.error != null) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                sync.error!,
                style: context.texts.bodySmall?.copyWith(
                  color: palette.danger,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (sync.dead > 0) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                '${sync.dead} opération(s) en erreur définitive. '
                'Corrigez le document concerné ou abandonnez-les.',
                style: context.texts.bodySmall?.copyWith(
                  color: palette.danger,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                FilledButton.icon(
                  onPressed: sync.busy
                      ? null
                      : () {
                          ref.read(syncProvider.notifier).syncNow();
                        },
                  icon: const Icon(Icons.sync_rounded, size: 18),
                  label: const Text('Synchroniser maintenant'),
                ),
                if (sync.dead > 0) ...<Widget>[
                  OutlinedButton(
                    onPressed: () {
                      ref.read(syncProvider.notifier).retryDead();
                    },
                    child: const Text('Réessayer les erreurs'),
                  ),
                  TextButton(
                    onPressed: () {
                      ref.read(syncProvider.notifier).discardDead();
                    },
                    child: const Text('Abandonner'),
                  ),
                ],
              ],
            ),
            ..._conflictList(context, ref),
          ],
        ],
      ),
    );
  }

  List<Widget> _conflictList(BuildContext context, WidgetRef ref) {
    final List<SyncConflictRecord> conflicts = ref
        .watch(syncStoreProvider)
        .conflicts()
        .where((SyncConflictRecord conflict) => !conflict.resolved)
        .take(3)
        .toList();

    if (conflicts.isEmpty) return const <Widget>[];

    return <Widget>[
      const SizedBox(height: 12),
      const Divider(height: 1),
      const SizedBox(height: 10),
      Text(
        'Conflits à vérifier',
        style: context.texts.titleSmall,
      ),
      const SizedBox(height: 6),
      for (final SyncConflictRecord conflict in conflicts)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Text(
                  conflict.message,
                  style: context.texts.bodySmall?.copyWith(
                    color: context.palette.muted,
                    height: 1.35,
                  ),
                ),
              ),
              TextButton(
                onPressed: () {
                  ref.read(syncProvider.notifier).resolveConflict(conflict.id);
                },
                child: const Text('Résolu'),
              ),
            ],
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final CompanySettings settings = ref.watch(settingsProvider);
    final ThemeMode themeMode = ref.watch(themeModeProvider);
    final bool defaults =
        ref.watch(usingDefaultCodesProvider).valueOrNull ?? false;

    return PageFrame(
      maxWidth: 960,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
        children: <Widget>[
          Row(
            children: <Widget>[
              const BrandMark(size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      settings.name,
                      style: context.texts.titleLarge?.copyWith(fontSize: 18),
                    ),
                    Text(
                      'Paramètres de l\'entreprise',
                      style: context.texts.bodySmall?.copyWith(
                        color: palette.muted,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              StatusChip(
                label: 'Propriétaire',
                tone: AppChipTone.primary,
                dense: true,
              ),
            ],
          ),
          const SizedBox(height: 14),
          SectionCard(
            title: 'Identité de l\'entreprise',
            subtitle:
                'Utilisée sur les factures, devis et dans l\'application.',
            leading: const Icon(Icons.storefront_outlined, size: 21),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(color: palette.line),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: _logoBytes == null
                          ? const BrandMark(size: 58, withShadow: false)
                          : Image.memory(
                              _logoBytes!,
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) =>
                                  const BrandMark(size: 58, withShadow: false),
                            ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('Logo', style: context.texts.titleSmall),
                          const SizedBox(height: 2),
                          Text(
                            'JPG ou PNG · 1,5 Mo maximum',
                            style: context.texts.bodySmall?.copyWith(
                              color: palette.muted,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Wrap(
                            spacing: 6,
                            children: <Widget>[
                              OutlinedButton(
                                onPressed: _pickLogo,
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 36),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                ),
                                child: Text(
                                  _logoBytes == null ? 'Choisir' : 'Changer',
                                ),
                              ),
                              if (_logoBytes != null)
                                TextButton(
                                  onPressed: _removeLogo,
                                  style: TextButton.styleFrom(
                                    foregroundColor: palette.danger,
                                    minimumSize: const Size(0, 36),
                                  ),
                                  child: const Text('Retirer'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Divider(height: 1, color: palette.lineSoft),
                const SizedBox(height: 16),
                FieldGroup(
                  label: 'Nom de l\'entreprise',
                  requiredField: true,
                  child: TextField(controller: _name),
                ),
                const SizedBox(height: 13),
                FieldGroup(
                  label: 'Activités',
                  child: TextField(
                    controller: _activities,
                    textCapitalization: TextCapitalization.sentences,
                  ),
                ),
                const SizedBox(height: 13),
                FieldGroup(
                  label: 'Adresse',
                  child: TextField(
                    controller: _address,
                    textCapitalization: TextCapitalization.sentences,
                  ),
                ),
                const SizedBox(height: 13),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: FieldGroup(
                        label: 'Téléphone 1',
                        child: TextField(
                          controller: _phone1,
                          keyboardType: TextInputType.phone,
                          inputFormatters: AppInput.phone,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FieldGroup(
                        label: 'Téléphone 2',
                        child: TextField(
                          controller: _phone2,
                          keyboardType: TextInputType.phone,
                          inputFormatters: AppInput.phone,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 13),
                FieldGroup(
                  label: 'E-mail',
                  child: TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                  ),
                ),
                const SizedBox(height: 13),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: FieldGroup(
                        label: 'RCCM',
                        child: TextField(controller: _rccm),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FieldGroup(
                        label: 'IFU',
                        child: TextField(controller: _ifu),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 13),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: FieldGroup(
                        label: 'Nom du propriétaire',
                        helper: 'Accueil et journal',
                        child: TextField(
                          controller: _ownerName,
                          textCapitalization: TextCapitalization.words,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FieldGroup(
                        label: 'Nom de l\'employé',
                        helper: 'Accueil et journal',
                        child: TextField(
                          controller: _employeeName,
                          textCapitalization: TextCapitalization.words,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 13),
                FieldGroup(
                  label: 'Pied de page personnalisable',
                  helper: 'Répété en bas de chaque page du document.',
                  child: TextField(
                    controller: _footer,
                    textCapitalization: TextCapitalization.sentences,
                    minLines: 2,
                    maxLines: 3,
                  ),
                ),
                const SizedBox(height: 13),
                FieldGroup(
                  label: 'Texte par défaut du contrat de location',
                  helper:
                      'Pré-rempli sur les documents, modifiable au cas par cas.',
                  child: TextField(
                    controller: _contract,
                    minLines: 5,
                    maxLines: 12,
                    textAlignVertical: TextAlignVertical.top,
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check_rounded, size: 19),
                  label: const Text('Enregistrer les paramètres'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Apparence',
            leading: const Icon(Icons.palette_outlined, size: 21),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'Thème',
                  style: context.texts.labelMedium?.copyWith(
                    color: palette.muted,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 7),
                AppSegmented<ThemeMode>(
                  value: themeMode,
                  options: const <SegmentOption<ThemeMode>>[
                    SegmentOption<ThemeMode>(
                      value: ThemeMode.system,
                      label: 'Système',
                    ),
                    SegmentOption<ThemeMode>(
                      value: ThemeMode.light,
                      label: 'Clair',
                    ),
                    SegmentOption<ThemeMode>(
                      value: ThemeMode.dark,
                      label: 'Sombre',
                    ),
                  ],
                  onChanged: (ThemeMode value) =>
                      ref.read(themeModeProvider.notifier).setMode(value),
                ),
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: AppColors.green,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 19,
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Vert Poteau Teck',
                            style: context.texts.titleSmall?.copyWith(
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            'Couleur d\'accent · d\'autres couleurs plus tard',
                            style: context.texts.bodySmall?.copyWith(
                              color: palette.muted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            onTap: () => context.push(AppRoutes.accessCodes),
            leading: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: palette.primaryTint,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.key_rounded,
                size: 20,
                color: palette.onPrimaryTint,
              ),
            ),
            title: 'Codes d\'accès',
            subtitle:
                'Propriétaire et employé · hachés, vérifiés sans internet',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (defaults)
                  const StatusChip(
                    label: 'Par défaut',
                    tone: AppChipTone.warning,
                    dense: true,
                  ),
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right_rounded,
                  color: palette.muted,
                  size: 20,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _syncCard(context, ref),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Hors connexion et données',
            leading: const Icon(Icons.cloud_off_outlined, size: 21),
            child: Column(
              children: <Widget>[
                _InfoRow(
                  icon: Icons.offline_bolt_outlined,
                  title: 'Fonctionne sans internet',
                  subtitle:
                      'Factures, stock, alertes et PDF sont calculés sur l\'appareil.',
                ),
                const SizedBox(height: 11),
                _InfoRow(
                  icon: Icons.storage_rounded,
                  title: 'Données locales',
                  subtitle:
                      'Hive / IndexedDB pour les données, stockage sécurisé pour les codes.',
                ),
                const SizedBox(height: 11),
                _InfoRow(
                  icon: Icons.info_outline_rounded,
                  title: 'Version ${AppConstants.appVersion}',
                  subtitle: 'Conçu pour ETS Poteau Teck · Savè, Bénin',
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => showLicensePage(
                      context: context,
                      applicationName: 'Poteau Teck',
                      applicationVersion: AppConstants.appVersion,
                      applicationLegalese: 'ETS Poteau Teck · Savè, Bénin',
                    ),
                    child: const Text('Licences open source'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _logout,
            icon: Icon(Icons.logout_rounded, size: 19, color: palette.danger),
            label: Text(
              'Se déconnecter',
              style: TextStyle(color: palette.danger),
            ),
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: palette.danger.withOpacity(0.5)),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Poteau Teck · ${AppConstants.appVersion}',
            textAlign: TextAlign.center,
            style: context.texts.bodySmall?.copyWith(
              color: palette.muted.withOpacity(0.6),
              fontSize: 10.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(icon, size: 18, color: palette.muted),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: context.texts.titleSmall?.copyWith(fontSize: 12.5),
              ),
              Text(
                subtitle,
                style: context.texts.bodySmall?.copyWith(
                  color: palette.muted,
                  fontSize: 11,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
