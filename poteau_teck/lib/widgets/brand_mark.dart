import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_colors.dart';
import '../providers/settings_provider.dart';

/// Monogramme de marque utilisé quand aucun logo n'est défini.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 40, this.withShadow = true});

  final double size;
  final bool withShadow;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final Color foreground = Theme.of(context).colorScheme.onPrimary;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: palette.primary,
        borderRadius: BorderRadius.circular(size * 0.3),
        boxShadow: withShadow
            ? <BoxShadow>[
                BoxShadow(
                  color: palette.primary.withOpacity(0.24),
                  blurRadius: size * 0.38,
                  offset: Offset(0, size * 0.12),
                ),
              ]
            : null,
      ),
      alignment: Alignment.center,
      child: Text(
        'PT',
        style: TextStyle(
          fontFamily: 'Manrope',
          fontSize: size * 0.36,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
          height: 1,
          color: foreground,
        ),
      ),
    );
  }
}

/// Logo de l'entreprise s'il existe, sinon le monogramme.
class CompanyLogo extends ConsumerWidget {
  const CompanyLogo({super.key, this.size = 40, this.withShadow = true});

  final double size;
  final bool withShadow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    if (!settings.hasLogo) {
      return BrandMark(size: size, withShadow: withShadow);
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.3),
        border: Border.all(color: context.palette.line),
        color: Colors.white,
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.memory(
        settings.logoBytes!,
        fit: BoxFit.contain,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => BrandMark(size: size, withShadow: false),
      ),
    );
  }
}
