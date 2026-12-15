import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/company_settings.dart';
import '../../data/models/enums.dart';
import '../../data/services/secure_code_service.dart';
import '../../data/sync/sync_auth_service.dart';
import '../../providers/app_providers.dart';
import '../../widgets/app_dialogs.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/labeled_field.dart';
import '../../widgets/page_frame.dart';
import '../../widgets/section_card.dart';
import '../../widgets/status_chip.dart';

class AccessCodesPage extends ConsumerWidget {
  const AccessCodesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AuthState auth = ref.watch(authProvider);
    final bool isOwner = auth.user?.isOwner ?? false;

    if (!isOwner) {
      return Scaffold(
        appBar: AppBar(title: const Text('Codes d\'accès')),
        body: const EmptyState(
          icon: Icons.lock_outline_rounded,
          title: 'Accès réservé',
          message: 'Seul le propriétaire peut modifier les codes d\'accès.',
        ),
      );
    }

    final SyncStatus sync = ref.watch(syncProvider);

    if (sync.enabled) {
      return const _SyncAccessCodesPage();
    }

    return const _LocalAccessCodesPage();
  }
}

/// Mode local (sans serveur) : deux codes génériques propriétaire / employé.
class _LocalAccessCodesPage extends ConsumerWidget {
  const _LocalAccessCodesPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppPalette palette = context.palette;
    final CompanySettings settings = ref.watch(settingsProvider);
    final bool defaults =
        ref.watch(usingDefaultCodesProvider).valueOrNull ?? false;

    return Scaffold(
      appBar: AppBar(title: const Text('Codes d\'accès')),
      body: PageFrame(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: <Widget>[
            _InfoBanner(
              text: 'Les codes sont hachés et vérifiés sur l\'appareil, sans '
                  'internet. Après ${AppConstants.maxLoginAttempts} essais '
                  'incorrects, l\'accès est bloqué '
                  '${AppConstants.lockoutDuration.inSeconds} secondes.',
            ),
            if (defaults) ...<Widget>[
              const SizedBox(height: 12),
              const _DefaultCodesWarning(),
            ],
            const SizedBox(height: 14),
            _AccountCard(
              name: settings.ownerDisplayName,
              subtitle: '4 à 8 chiffres · jamais stocké en clair',
              roleLabel: UserRole.owner.label,
              actions: <Widget>[
                OutlinedButton(
                  onPressed: () => _changeCode(context, ref, UserRole.owner),
                  child: const Text('Modifier'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _AccountCard(
              name: settings.employeeDisplayName,
              subtitle: '4 à 8 chiffres · jamais stocké en clair',
              roleLabel: UserRole.employee.label,
              actions: <Widget>[
                OutlinedButton(
                  onPressed: () => _changeCode(context, ref, UserRole.employee),
                  child: const Text('Modifier'),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Center(
              child: TextButton.icon(
                onPressed: () => _reset(context, ref),
                icon: Icon(
                  Icons.restart_alt_rounded,
                  size: 18,
                  color: palette.danger,
                ),
                label: Text(
                  'Rétablir les codes par défaut',
                  style: TextStyle(color: palette.danger),
                ),
              ),
            ),
            Text(
              'Utile en cas de perte des codes. Les codes par défaut sont '
              'rappelés à la connexion tant qu\'ils n\'ont pas été changés.',
              textAlign: TextAlign.center,
              style: context.texts.bodySmall?.copyWith(
                color: palette.muted,
                fontSize: 10.5,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _changeCode(
    BuildContext context,
    WidgetRef ref,
    UserRole role,
  ) async {
    final _CodeChange? change = await showDialog<_CodeChange>(
      context: context,
      builder: (BuildContext dialogContext) => _AccountCodeDialog(
        title: 'Code ${role.label.toLowerCase()}',
        description: 'Choisissez un code de ${AppConstants.codeMinLength} à '
            '${AppConstants.codeMaxLength} chiffres. Il sera demandé à la '
            'prochaine ouverture.',
        requireCurrentCode: false,
        minLength: AppConstants.codeMinLength,
        maxLength: AppConstants.codeMaxLength,
      ),
    );
    if (change == null || !context.mounted) return;

    try {
      final SecureCodeService service = ref.read(secureCodeServiceProvider);
      final UserRole other =
          role == UserRole.owner ? UserRole.employee : UserRole.owner;
      if (await service.verify(other, change.newCode)) {
        if (!context.mounted) return;
        showAppSnackBar(
          context,
          'Ce code est déjà utilisé par ${other.label.toLowerCase()}.',
          isError: true,
        );
        return;
      }
      await service.changeCode(role, change.newCode);
      ref.invalidate(usingDefaultCodesProvider);
      if (!context.mounted) return;
      showAppSnackBar(
        context,
        'Code ${role.label.toLowerCase()} modifié.',
        isSuccess: true,
      );
    } catch (_) {
      if (!context.mounted) return;
      showAppSnackBar(
        context,
        'Modification impossible : stockage sécurisé indisponible.',
        isError: true,
      );
    }
  }

  Future<void> _reset(BuildContext context, WidgetRef ref) async {
    final bool confirmed = await showConfirmDialog(
      context,
      title: 'Rétablir les codes par défaut ?',
      message: 'Propriétaire : ${AppConstants.defaultOwnerCode}\n'
          'Employé : ${AppConstants.defaultEmployeeCode}\n\n'
          'Toute personne connaissant ces codes pourra ouvrir l\'application.',
      confirmLabel: 'Rétablir',
      danger: true,
      icon: Icons.restart_alt_rounded,
    );
    if (!confirmed || !context.mounted) return;

    try {
      await ref.read(secureCodeServiceProvider).resetToDefaults();
      ref.invalidate(usingDefaultCodesProvider);
      if (!context.mounted) return;
      showAppSnackBar(
        context,
        'Codes par défaut rétablis.',
        isSuccess: true,
      );
    } catch (_) {
      if (!context.mounted) return;
      showAppSnackBar(
        context,
        'Réinitialisation impossible.',
        isError: true,
      );
    }
  }
}

/// Mode synchronisé : comptes nominatifs gérés sur le serveur, empreintes
/// hors ligne sur l'appareil.
class _SyncAccessCodesPage extends ConsumerStatefulWidget {
  const _SyncAccessCodesPage();

  @override
  ConsumerState<_SyncAccessCodesPage> createState() =>
      _SyncAccessCodesPageState();
}

class _SyncAccessCodesPageState extends ConsumerState<_SyncAccessCodesPage> {
  List<Map<String, dynamic>> _users = <Map<String, dynamic>>[];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final SyncUsersResult result =
        await ref.read(syncProvider.notifier).fetchUsers();
    if (!mounted) return;
    setState(() {
      _loading = false;
      _users = result.users;
      _error = result.error;
    });
  }

  Map<String, dynamic>? _firstOfRole(String role) {
    for (final Map<String, dynamic> user in _users) {
      if (user['role'] == role) return user;
    }
    return null;
  }

  List<Map<String, dynamic>> get _employees => _users
      .where((Map<String, dynamic> user) => user['role'] == 'employee')
      .toList();

  int get _minLength {
    final int min = ref.read(syncProvider).codePolicy.minLength;
    return min > 0 ? min : 4;
  }

  int get _maxLength {
    final int max = ref.read(syncProvider).codePolicy.maxLength;
    return max > 0 ? max : 8;
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final CompanySettings settings = ref.watch(settingsProvider);
    final bool defaults =
        ref.watch(usingDefaultCodesProvider).valueOrNull ?? false;
    final Map<String, dynamic>? owner = _firstOfRole('owner');
    final String ownerName =
        (owner?['name'] as String?)?.trim().isNotEmpty == true
            ? (owner!['name'] as String).trim()
            : settings.ownerDisplayName;
    final List<Map<String, dynamic>> employees = _employees;

    return Scaffold(
      appBar: AppBar(title: const Text('Codes d\'accès')),
      body: PageFrame(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: <Widget>[
              const _InfoBanner(
                text: 'Chaque employé possède un compte nominatif et un code '
                    'personnel. Les empreintes des comptes actifs sont '
                    'conservées hors ligne sur cet appareil ; leur gestion '
                    'exige une connexion au serveur.',
              ),
              if (defaults) ...<Widget>[
                const SizedBox(height: 12),
                const _DefaultCodesWarning(),
              ],
              const SizedBox(height: 14),
              _AccountCard(
                name: ownerName,
                subtitle: 'Code propriétaire · accès complet',
                roleLabel: 'Propriétaire',
                actions: <Widget>[
                  OutlinedButton(
                    onPressed: _changeOwnerCode,
                    child: const Text('Modifier le code'),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Employés (${employees.length})',
                      style: context.texts.titleMedium,
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: _addEmployee,
                    icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                    label: const Text('Ajouter'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null)
                SectionCard(
                  child: Column(
                    children: <Widget>[
                      Icon(
                        Icons.cloud_off_rounded,
                        size: 28,
                        color: palette.muted,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: context.texts.bodySmall,
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton(
                        onPressed: _load,
                        child: const Text('Réessayer'),
                      ),
                    ],
                  ),
                )
              else if (employees.isEmpty)
                SectionCard(
                  child: Text(
                    'Aucun employé enregistré. Ajoutez un compte nominatif '
                    'pour chaque employé afin qu\'il se connecte avec son '
                    'propre code.',
                    style: context.texts.bodySmall?.copyWith(
                      color: palette.muted,
                      height: 1.45,
                    ),
                  ),
                )
              else
                for (final Map<String, dynamic> employee in employees) ...<Widget>[
                  _EmployeeCard(
                    employee: employee,
                    onChangeCode: () => _changeEmployeeCode(employee),
                    onRename: () => _renameEmployee(employee),
                    onToggleActive: () => _toggleEmployee(employee),
                  ),
                  const SizedBox(height: 10),
                ],
              const SizedBox(height: 12),
              Center(
                child: TextButton.icon(
                  onPressed: _resetOwnerCode,
                  icon: Icon(
                    Icons.restart_alt_rounded,
                    size: 18,
                    color: palette.danger,
                  ),
                  label: Text(
                    'Rétablir le code propriétaire par défaut',
                    style: TextStyle(color: palette.danger),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _changeOwnerCode() async {
    final _CodeChange? change = await showDialog<_CodeChange>(
      context: context,
      builder: (BuildContext dialogContext) => _AccountCodeDialog(
        title: 'Code propriétaire',
        description: 'Saisissez votre code actuel puis choisissez un nouveau '
            'code de $_minLength à $_maxLength chiffres.',
        requireCurrentCode: true,
        minLength: _minLength,
        maxLength: _maxLength,
      ),
    );
    if (change == null || !mounted) return;

    final String? error = await ref.read(syncProvider.notifier).changeCode(
          role: 'owner',
          currentCode: change.currentCode,
          newCode: change.newCode,
        );
    if (!mounted) return;
    if (error != null) {
      showAppSnackBar(context, error, isError: true);
      return;
    }
    ref.invalidate(usingDefaultCodesProvider);
    showAppSnackBar(context, 'Code propriétaire modifié.', isSuccess: true);
  }

  Future<void> _resetOwnerCode() async {
    final String? current = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) => const _CurrentCodeDialog(),
    );
    if (current == null || !mounted) return;

    final String? error = await ref.read(syncProvider.notifier).resetCodes(
          role: 'owner',
          currentCode: current,
        );
    if (!mounted) return;
    if (error != null) {
      showAppSnackBar(context, error, isError: true);
      return;
    }
    ref.invalidate(usingDefaultCodesProvider);
    showAppSnackBar(
      context,
      'Code propriétaire rétabli par défaut.',
      isSuccess: true,
    );
  }

  Future<void> _addEmployee() async {
    final _EmployeeDraft? draft = await showDialog<_EmployeeDraft>(
      context: context,
      builder: (BuildContext dialogContext) => _EmployeeFormDialog(
        title: 'Nouvel employé',
        minLength: _minLength,
        maxLength: _maxLength,
      ),
    );
    if (draft == null || !mounted) return;

    final String? error = await ref.read(syncProvider.notifier).createEmployee(
          name: draft.name,
          code: draft.code,
        );
    if (!mounted) return;
    if (error != null) {
      showAppSnackBar(context, error, isError: true);
      return;
    }
    showAppSnackBar(
      context,
      'Compte de ${draft.name} créé.',
      isSuccess: true,
    );
    await _load();
  }

  Future<void> _renameEmployee(Map<String, dynamic> employee) async {
    final String userId = employee['id'] as String? ?? '';
    final String initialName = employee['name'] as String? ?? '';
    final String? name = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) =>
          _RenameDialog(initialName: initialName),
    );
    if (name == null || !mounted) return;

    final String? error = await ref.read(syncProvider.notifier).updateEmployee(
          userId: userId,
          name: name,
        );
    if (!mounted) return;
    if (error != null) {
      showAppSnackBar(context, error, isError: true);
      return;
    }
    showAppSnackBar(context, 'Employé renommé.', isSuccess: true);
    await _load();
  }

  Future<void> _changeEmployeeCode(Map<String, dynamic> employee) async {
    final String userId = employee['id'] as String? ?? '';
    final String name = employee['name'] as String? ?? 'Employé';
    final _CodeChange? change = await showDialog<_CodeChange>(
      context: context,
      builder: (BuildContext dialogContext) => _AccountCodeDialog(
        title: 'Code de $name',
        description: 'Saisissez votre code propriétaire actuel puis le '
            'nouveau code personnel de $name ($_minLength à $_maxLength '
            'chiffres).',
        requireCurrentCode: true,
        minLength: _minLength,
        maxLength: _maxLength,
      ),
    );
    if (change == null || !mounted) return;

    final String? error =
        await ref.read(syncProvider.notifier).updateEmployeeCode(
              userId: userId,
              currentCode: change.currentCode,
              newCode: change.newCode,
            );
    if (!mounted) return;
    if (error != null) {
      showAppSnackBar(context, error, isError: true);
      return;
    }
    showAppSnackBar(
      context,
      'Code de $name modifié.',
      isSuccess: true,
    );
    await _load();
  }

  Future<void> _toggleEmployee(Map<String, dynamic> employee) async {
    final String userId = employee['id'] as String? ?? '';
    final String name = employee['name'] as String? ?? 'Employé';
    final bool active = employee['is_active'] != false;

    final bool confirmed = await showConfirmDialog(
      context,
      title: active ? 'Désactiver ce compte ?' : 'Réactiver ce compte ?',
      message: active
          ? '$name ne pourra plus se connecter ni synchroniser tant que le '
              'compte sera désactivé. Les documents déjà créés sont conservés.'
          : '$name pourra de nouveau se connecter avec son code personnel.',
      confirmLabel: active ? 'Désactiver' : 'Réactiver',
      danger: active,
      icon: active
          ? Icons.person_off_rounded
          : Icons.person_add_alt_1_rounded,
    );
    if (!confirmed || !mounted) return;

    final String? error = await ref.read(syncProvider.notifier).updateEmployee(
          userId: userId,
          isActive: !active,
        );
    if (!mounted) return;
    if (error != null) {
      showAppSnackBar(context, error, isError: true);
      return;
    }
    showAppSnackBar(
      context,
      active ? 'Compte désactivé.' : 'Compte réactivé.',
      isSuccess: true,
    );
    await _load();
  }
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.primaryTint,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            Icons.security_rounded,
            size: 21,
            color: palette.onPrimaryTint,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: context.texts.bodySmall?.copyWith(
                color: palette.onPrimaryTint,
                height: 1.45,
                fontSize: 11.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DefaultCodesWarning extends StatelessWidget {
  const _DefaultCodesWarning();

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: palette.warningTint,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            Icons.warning_amber_rounded,
            size: 20,
            color: palette.onWarningTint,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Codes par défaut encore actifs',
                  style: context.texts.titleSmall?.copyWith(
                    color: palette.onWarningTint,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Changez les codes par défaut pour protéger l\'application.',
                  style: context.texts.bodySmall?.copyWith(
                    color: palette.onWarningTint,
                    height: 1.4,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard({
    required this.name,
    required this.subtitle,
    required this.roleLabel,
    required this.actions,
    this.isActive = true,
  });

  final String name;
  final String subtitle;
  final String roleLabel;
  final bool isActive;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final String initial =
        name.trim().isEmpty ? '?' : name.trim().substring(0, 1).toUpperCase();

    return Opacity(
      opacity: isActive ? 1 : 0.65,
      child: SectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: palette.primaryTint,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    initial,
                    style: context.texts.titleMedium?.copyWith(
                      color: palette.onPrimaryTint,
                      fontSize: 18,
                    ),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          Text(name, style: context.texts.titleSmall),
                          StatusChip(
                            label: roleLabel,
                            tone: AppChipTone.neutral,
                            dense: true,
                          ),
                          if (!isActive)
                            StatusChip(
                              label: 'Désactivé',
                              tone: AppChipTone.danger,
                              dense: true,
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: context.texts.bodySmall?.copyWith(
                          color: palette.muted,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (actions.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                alignment: WrapAlignment.end,
                children: actions,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EmployeeCard extends StatelessWidget {
  const _EmployeeCard({
    required this.employee,
    required this.onChangeCode,
    required this.onRename,
    required this.onToggleActive,
  });

  final Map<String, dynamic> employee;
  final VoidCallback onChangeCode;
  final VoidCallback onRename;
  final VoidCallback onToggleActive;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final String name = employee['name'] as String? ?? 'Employé';
    final bool active = employee['is_active'] != false;
    final int codeVersion = (employee['code_version'] as num?)?.toInt() ?? 1;

    return _AccountCard(
      name: name,
      subtitle: 'Compte nominatif · code personnel (v$codeVersion)',
      roleLabel: 'Employé',
      isActive: active,
      actions: <Widget>[
        OutlinedButton(
          onPressed: onChangeCode,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 36),
            padding: const EdgeInsets.symmetric(horizontal: 10),
          ),
          child: const Text('Code'),
        ),
        TextButton(
          onPressed: onRename,
          style: TextButton.styleFrom(
            minimumSize: const Size(0, 36),
            padding: const EdgeInsets.symmetric(horizontal: 8),
          ),
          child: const Text('Renommer'),
        ),
        TextButton(
          onPressed: onToggleActive,
          style: TextButton.styleFrom(
            minimumSize: const Size(0, 36),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            foregroundColor: active ? palette.danger : palette.primary,
          ),
          child: Text(active ? 'Désactiver' : 'Réactiver'),
        ),
      ],
    );
  }
}

class _CodeChange {
  const _CodeChange({required this.currentCode, required this.newCode});

  final String currentCode;
  final String newCode;
}

class _EmployeeDraft {
  const _EmployeeDraft({required this.name, required this.code});

  final String name;
  final String code;
}

class _AccountCodeDialog extends StatefulWidget {
  const _AccountCodeDialog({
    required this.title,
    required this.description,
    required this.requireCurrentCode,
    required this.minLength,
    required this.maxLength,
  });

  final String title;
  final String description;
  final bool requireCurrentCode;
  final int minLength;
  final int maxLength;

  @override
  State<_AccountCodeDialog> createState() => _AccountCodeDialogState();
}

class _AccountCodeDialogState extends State<_AccountCodeDialog> {
  final TextEditingController _current = TextEditingController();
  final TextEditingController _code = TextEditingController();
  final TextEditingController _confirm = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _code.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _submit() {
    final String code = _code.text.trim();
    final String confirm = _confirm.text.trim();

    if (widget.requireCurrentCode && _current.text.trim().isEmpty) {
      setState(() => _error = 'Saisissez votre code actuel.');
      return;
    }
    if (code.length < widget.minLength) {
      setState(() => _error =
          'Le code doit contenir au moins ${widget.minLength} chiffres.');
      return;
    }
    if (code.length > widget.maxLength) {
      setState(() => _error =
          'Le code doit contenir au maximum ${widget.maxLength} chiffres.');
      return;
    }
    if (code != confirm) {
      setState(() => _error = 'Les deux codes ne correspondent pas.');
      return;
    }
    Navigator.of(context).pop(
      _CodeChange(currentCode: _current.text.trim(), newCode: code),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(widget.description, style: context.texts.bodySmall),
            if (widget.requireCurrentCode) ...<Widget>[
              const SizedBox(height: 14),
              FieldGroup(
                label: 'Votre code actuel',
                requiredField: true,
                child: TextField(
                  controller: _current,
                  autofocus: true,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  inputFormatters: AppInput.code,
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                  decoration: const InputDecoration(hintText: '••••'),
                ),
              ),
            ],
            const SizedBox(height: 14),
            FieldGroup(
              label: 'Nouveau code',
              requiredField: true,
              child: TextField(
                controller: _code,
                autofocus: !widget.requireCurrentCode,
                obscureText: true,
                keyboardType: TextInputType.number,
                inputFormatters: AppInput.code,
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                decoration: const InputDecoration(hintText: '••••'),
              ),
            ),
            const SizedBox(height: 12),
            FieldGroup(
              label: 'Confirmer le code',
              requiredField: true,
              child: TextField(
                controller: _confirm,
                obscureText: true,
                keyboardType: TextInputType.number,
                inputFormatters: AppInput.code,
                onSubmitted: (_) => _submit(),
                decoration: const InputDecoration(hintText: '••••'),
              ),
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: context.texts.bodySmall?.copyWith(
                  color: context.palette.danger,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}

class _EmployeeFormDialog extends StatefulWidget {
  const _EmployeeFormDialog({
    required this.title,
    required this.minLength,
    required this.maxLength,
  });

  final String title;
  final int minLength;
  final int maxLength;

  @override
  State<_EmployeeFormDialog> createState() => _EmployeeFormDialogState();
}

class _EmployeeFormDialogState extends State<_EmployeeFormDialog> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _code = TextEditingController();
  final TextEditingController _confirm = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _submit() {
    final String name = _name.text.trim();
    final String code = _code.text.trim();
    final String confirm = _confirm.text.trim();

    if (name.isEmpty) {
      setState(() => _error = 'Saisissez le nom de l\'employé.');
      return;
    }
    if (code.length < widget.minLength) {
      setState(() => _error =
          'Le code doit contenir au moins ${widget.minLength} chiffres.');
      return;
    }
    if (code.length > widget.maxLength) {
      setState(() => _error =
          'Le code doit contenir au maximum ${widget.maxLength} chiffres.');
      return;
    }
    if (code != confirm) {
      setState(() => _error = 'Les deux codes ne correspondent pas.');
      return;
    }
    Navigator.of(context).pop(_EmployeeDraft(name: name, code: code));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              'Créez un compte nominatif avec un code personnel de '
              '${widget.minLength} à ${widget.maxLength} chiffres. '
              'L\'employé pourra s\'en servir même hors ligne après sa '
              'première connexion.',
              style: context.texts.bodySmall,
            ),
            const SizedBox(height: 14),
            FieldGroup(
              label: 'Nom de l\'employé',
              requiredField: true,
              child: TextField(
                controller: _name,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                decoration: const InputDecoration(hintText: 'Ex. Awa Dossou'),
              ),
            ),
            const SizedBox(height: 12),
            FieldGroup(
              label: 'Code personnel',
              requiredField: true,
              child: TextField(
                controller: _code,
                obscureText: true,
                keyboardType: TextInputType.number,
                inputFormatters: AppInput.code,
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                decoration: const InputDecoration(hintText: '••••'),
              ),
            ),
            const SizedBox(height: 12),
            FieldGroup(
              label: 'Confirmer le code',
              requiredField: true,
              child: TextField(
                controller: _confirm,
                obscureText: true,
                keyboardType: TextInputType.number,
                inputFormatters: AppInput.code,
                onSubmitted: (_) => _submit(),
                decoration: const InputDecoration(hintText: '••••'),
              ),
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: context.texts.bodySmall?.copyWith(
                  color: context.palette.danger,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Créer le compte'),
        ),
      ],
    );
  }
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.initialName});

  final String initialName;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final TextEditingController _name =
      TextEditingController(text: widget.initialName);
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final String name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Saisissez un nom.');
      return;
    }
    Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Renommer l\'employé'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          FieldGroup(
            label: 'Nom de l\'employé',
            requiredField: true,
            child: TextField(
              controller: _name,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              decoration: const InputDecoration(hintText: 'Nom complet'),
            ),
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: context.texts.bodySmall?.copyWith(
                color: context.palette.danger,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}

class _CurrentCodeDialog extends StatefulWidget {
  const _CurrentCodeDialog();

  @override
  State<_CurrentCodeDialog> createState() => _CurrentCodeDialogState();
}

class _CurrentCodeDialogState extends State<_CurrentCodeDialog> {
  final TextEditingController _code = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _submit() {
    final String code = _code.text.trim();

    if (code.isEmpty) {
      setState(() => _error = 'Saisissez votre code actuel.');
      return;
    }

    Navigator.of(context).pop(code);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Code actuel'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            'La réinitialisation sera appliquée sur le serveur et sur tous '
            'les appareils synchronisés.',
            style: context.texts.bodySmall,
          ),
          const SizedBox(height: 14),
          FieldGroup(
            label: 'Votre code actuel',
            requiredField: true,
            child: TextField(
              controller: _code,
              autofocus: true,
              obscureText: true,
              keyboardType: TextInputType.number,
              inputFormatters: AppInput.code,
              onSubmitted: (_) => _submit(),
              decoration: const InputDecoration(hintText: '••••'),
            ),
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: context.texts.bodySmall?.copyWith(
                color: context.palette.danger,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Continuer'),
        ),
      ],
    );
  }
}
