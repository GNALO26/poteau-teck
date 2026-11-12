import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/company_settings.dart';
import '../../data/models/enums.dart';
import '../../data/services/secure_code_service.dart';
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
    final AppPalette palette = context.palette;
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

    final CompanySettings settings = ref.watch(settingsProvider);
    final bool defaults =
        ref.watch(usingDefaultCodesProvider).valueOrNull ?? false;
    final SyncStatus sync = ref.watch(syncProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Codes d\'accès')),
      body: PageFrame(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: <Widget>[
            Container(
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
                      sync.enabled
                          ? 'Les codes restent vérifiables hors ligne sur cet '
                              'appareil. En mode synchronisé, les modifier ou '
                              'les réinitialiser exige une connexion au serveur.'
                          : 'Les codes sont hachés et vérifiés sur l\'appareil, sans '
                              'internet. Après ${AppConstants.maxLoginAttempts} essais '
                              'incorrects, l\'accès est bloqué ${AppConstants.lockoutDuration.inSeconds} secondes.',
                      style: context.texts.bodySmall?.copyWith(
                        color: palette.onPrimaryTint,
                        height: 1.45,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (defaults) ...<Widget>[
              const SizedBox(height: 12),
              Container(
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
                            'Propriétaire : ${AppConstants.defaultOwnerCode} · '
                            'Employé : ${AppConstants.defaultEmployeeCode}. '
                            'Changez-les pour protéger l\'application.',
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
              ),
            ],
            const SizedBox(height: 14),
            _CodeCard(
              role: UserRole.owner,
              name: settings.ownerDisplayName,
              onEdit: () => _changeCode(context, ref, UserRole.owner),
            ),
            const SizedBox(height: 10),
            _CodeCard(
              role: UserRole.employee,
              name: settings.employeeDisplayName,
              onEdit: () => _changeCode(context, ref, UserRole.employee),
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
    final SyncStatus sync = ref.read(syncProvider);

    final _CodeChange? change = await showDialog<_CodeChange>(
      context: context,
      builder: (BuildContext dialogContext) => _ChangeCodeDialog(
        role: role,
        requireCurrentCode: sync.enabled,
        minLength:
            sync.enabled ? sync.codePolicy.minLength : AppConstants.codeMinLength,
        maxLength:
            sync.enabled ? sync.codePolicy.maxLength : AppConstants.codeMaxLength,
      ),
    );
    if (change == null || !context.mounted) return;

    if (sync.enabled) {
      final String? error = await ref.read(syncProvider.notifier).changeCode(
            role: role.name,
            currentCode: change.currentCode,
            newCode: change.newCode,
          );

      if (!context.mounted) return;

      if (error != null) {
        showAppSnackBar(context, error, isError: true);
        return;
      }

      ref.invalidate(usingDefaultCodesProvider);
      showAppSnackBar(
        context,
        'Code ${role.label.toLowerCase()} modifié.',
        isSuccess: true,
      );
      return;
    }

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
    final SyncStatus sync = ref.read(syncProvider);
    final bool confirmed = await showConfirmDialog(
      context,
      title: 'Rétablir les codes par défaut ?',
      message: 'Propriétaire : ${AppConstants.defaultOwnerCode}\n'
          'Employé : ${AppConstants.defaultEmployeeCode}\n\n'
          '${sync.enabled ? 'Le serveur et tous les appareils synchronisés '
              'recevront ces codes. ' : ''}'
          'Toute personne connaissant ces codes pourra ouvrir l\'application.',
      confirmLabel: 'Rétablir',
      danger: true,
      icon: Icons.restart_alt_rounded,
    );
    if (!confirmed || !context.mounted) return;

    if (sync.enabled) {
      final String? current = await showDialog<String>(
        context: context,
        builder: (BuildContext dialogContext) => const _CurrentCodeDialog(),
      );

      if (current == null || !context.mounted) return;

      final String? error = await ref.read(syncProvider.notifier).resetCodes(
            role: 'all',
            currentCode: current,
          );

      if (!context.mounted) return;

      if (error != null) {
        showAppSnackBar(context, error, isError: true);
        return;
      }

      ref.invalidate(usingDefaultCodesProvider);
      showAppSnackBar(
        context,
        'Codes par défaut rétablis.',
        isSuccess: true,
      );
      return;
    }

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

class _CodeChange {
  const _CodeChange({required this.currentCode, required this.newCode});

  final String currentCode;
  final String newCode;
}

class _CodeCard extends StatelessWidget {
  const _CodeCard({
    required this.role,
    required this.name,
    required this.onEdit,
  });

  final UserRole role;
  final String name;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return SectionCard(
      child: Row(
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
              role.initial,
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
                Row(
                  children: <Widget>[
                    Text(
                      'Code ${role.label.toLowerCase()}',
                      style: context.texts.titleSmall,
                    ),
                    const SizedBox(width: 6),
                    StatusChip(
                      label: role.label,
                      tone: AppChipTone.neutral,
                      dense: true,
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  name,
                  style: context.texts.bodySmall?.copyWith(
                    color: palette.muted,
                    fontSize: 11.5,
                  ),
                ),
                Text(
                  '4 à 8 chiffres · jamais stocké en clair',
                  style: context.texts.bodySmall?.copyWith(
                    color: palette.muted,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
          OutlinedButton(
            onPressed: onEdit,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 38),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            child: const Text('Modifier'),
          ),
        ],
      ),
    );
  }
}

class _ChangeCodeDialog extends StatefulWidget {
  const _ChangeCodeDialog({
    required this.role,
    required this.requireCurrentCode,
    required this.minLength,
    required this.maxLength,
  });

  final UserRole role;
  final bool requireCurrentCode;
  final int minLength;
  final int maxLength;

  @override
  State<_ChangeCodeDialog> createState() => _ChangeCodeDialogState();
}

class _ChangeCodeDialogState extends State<_ChangeCodeDialog> {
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
      title: Text('Code ${widget.role.label.toLowerCase()}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            widget.requireCurrentCode
                ? 'Le code actuel du propriétaire est demandé. Choisissez un '
                    'code de ${widget.minLength} à ${widget.maxLength} chiffres.'
                : 'Choisissez un code de ${widget.minLength} à '
                    '${widget.maxLength} chiffres. Il sera demandé à la '
                    'prochaine ouverture.',
            style: context.texts.bodySmall,
          ),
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
          child: const Text('Rétablir'),
        ),
      ],
    );
  }
}
