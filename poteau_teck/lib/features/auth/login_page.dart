import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/company_settings.dart';
import '../../providers/app_providers.dart';
import '../../widgets/brand_mark.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  bool _obscure = true;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      final AuthState auth = ref.read(authProvider);
      if (auth.lockedUntil != null) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final AuthNotifier notifier = ref.read(authProvider.notifier);
    await notifier.login(_controller.text);
    if (!mounted) return;
    final AuthState auth = ref.read(authProvider);
    if (!auth.isAuthenticated) {
      _controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _controller.text.length,
      );
      _focusNode.requestFocus();
      HapticFeedback.mediumImpact();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final CompanySettings settings = ref.watch(settingsProvider);
    final AuthState auth = ref.watch(authProvider);
    final bool showDefaults =
        ref.watch(usingDefaultCodesProvider).valueOrNull ?? false;

    final DateTime now = DateTime.now();
    final bool locked = auth.isLocked(now);
    final int seconds = auth.remainingSeconds(now);

    return Scaffold(
      body: Stack(
        children: <Widget>[
          Positioned(
            top: -110,
            right: -80,
            child: _Glow(
              color: palette.primaryTint,
              size: 280,
            ),
          ),
          Positioned(
            bottom: -130,
            left: -100,
            child: _Glow(
              color: palette.primary.withOpacity(0.07),
              size: 300,
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 430),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          const BrandMark(size: 52),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  settings.name,
                                  style: context.texts.titleLarge?.copyWith(
                                    fontSize: 18,
                                    color: palette.primaryDeep,
                                    letterSpacing: 0.1,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Savè, Bénin',
                                  style: context.texts.bodySmall?.copyWith(
                                    color: palette.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 40),
                      Text(
                        'Connexion',
                        style: context.texts.displaySmall?.copyWith(
                          fontSize: 34,
                          color: palette.text,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Entrez votre code d\'accès pour ouvrir l\'application.',
                        style: context.texts.bodyLarge?.copyWith(
                          color: palette.muted,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: palette.line),
                          boxShadow: <BoxShadow>[
                            BoxShadow(
                              color: Colors.black.withOpacity(0.05),
                              blurRadius: 28,
                              offset: const Offset(0, 12),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Text(
                              'Code d\'accès',
                              style: context.texts.labelMedium?.copyWith(
                                color: palette.muted,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _controller,
                              focusNode: _focusNode,
                              autofocus: true,
                              obscureText: _obscure,
                              keyboardType: TextInputType.number,
                              textInputAction: TextInputAction.done,
                              inputFormatters: AppInput.code,
                              onSubmitted: (_) {
                                if (!locked && !auth.busy) _submit();
                              },
                              onChanged: (_) {
                                if (auth.error != null) {
                                  ref.read(authProvider.notifier).clearError();
                                }
                              },
                              style: context.texts.headlineLarge?.copyWith(
                                fontSize: 26,
                                letterSpacing: 8,
                                color: palette.text,
                              ),
                              decoration: InputDecoration(
                                hintText: '••••',
                                hintStyle:
                                    context.texts.headlineLarge?.copyWith(
                                  fontSize: 26,
                                  letterSpacing: 8,
                                  color: palette.muted.withOpacity(0.45),
                                ),
                                prefixIcon: Icon(
                                  Icons.lock_outline_rounded,
                                  color: palette.muted,
                                ),
                                suffixIcon: IconButton(
                                  onPressed: () =>
                                      setState(() => _obscure = !_obscure),
                                  icon: Icon(
                                    _obscure
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                    color: palette.muted,
                                  ),
                                  tooltip: _obscure
                                      ? 'Afficher le code'
                                      : 'Masquer le code',
                                ),
                                counterText: '',
                              ),
                              maxLength: 8,
                            ),
                            if (auth.error != null) ...<Widget>[
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.all(11),
                                decoration: BoxDecoration(
                                  color: palette.dangerTint,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: <Widget>[
                                    Icon(
                                      Icons.error_outline_rounded,
                                      size: 18,
                                      color: palette.onDangerTint,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        auth.error!,
                                        style:
                                            context.texts.bodySmall?.copyWith(
                                          color: palette.onDangerTint,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),
                            FilledButton(
                              onPressed: auth.busy || locked ? null : _submit,
                              child: auth.busy
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                      ),
                                    )
                                  : Text(
                                      locked
                                          ? 'Réessayer dans ${seconds + 1} s'
                                          : 'Ouvrir l\'application',
                                    ),
                            ),
                          ],
                        ),
                      ),
                      if (showDefaults) ...<Widget>[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(13),
                          decoration: BoxDecoration(
                            color: palette.primaryTint,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Icon(
                                Icons.key_rounded,
                                size: 18,
                                color: palette.onPrimaryTint,
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Text(
                                  'Première ouverture — Propriétaire : '
                                  '${AppConstants.defaultOwnerCode} · '
                                  'Employé : ${AppConstants.defaultEmployeeCode}. '
                                  'Ces codes se modifient dans les Paramètres.',
                                  style: context.texts.bodySmall?.copyWith(
                                    color: palette.onPrimaryTint,
                                    height: 1.45,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 26),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Icon(
                            Icons.cloud_off_rounded,
                            size: 15,
                            color: palette.muted,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Fonctionne hors ligne.',
                              style: context.texts.bodySmall?.copyWith(
                                color: palette.muted,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'v${AppConstants.appVersion}',
                        textAlign: TextAlign.center,
                        style: context.texts.bodySmall?.copyWith(
                          color: palette.muted.withOpacity(0.65),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color,
        ),
      ),
    );
  }
}
