import 'package:flutter/material.dart';

import '../core/utils/currency.dart';

/// Compteur animé discret : les chiffres montent/descendent vers la valeur
/// courante sans rejouer l'animation à chaque rebuild.
class AnimatedCount extends StatelessWidget {
  const AnimatedCount({
    super.key,
    required this.value,
    this.style,
    this.currency = false,
    this.textAlign,
  });

  final int value;
  final TextStyle? style;
  final bool currency;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final bool reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    return TweenAnimationBuilder<int>(
      tween: IntTween(begin: 0, end: value),
      duration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 550),
      curve: Curves.easeOutCubic,
      builder: (BuildContext context, int animated, Widget? child) {
        return Text(
          currency ? formatFcfa(animated) : '$animated',
          style: style,
          textAlign: textAlign,
        );
      },
    );
  }
}
