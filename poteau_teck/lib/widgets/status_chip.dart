import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

enum AppChipTone { neutral, primary, success, warning, danger, outline }

/// Pastille de statut, compacte et lisible.
class StatusChip extends StatelessWidget {
  const StatusChip({
    super.key,
    required this.label,
    this.tone = AppChipTone.neutral,
    this.icon,
    this.dense = false,
  });

  final String label;
  final AppChipTone tone;
  final IconData? icon;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final Color background;
    final Color foreground;

    switch (tone) {
      case AppChipTone.neutral:
        background = palette.surfaceAlt;
        foreground = palette.muted;
      case AppChipTone.primary:
        background = palette.primaryTint;
        foreground = palette.onPrimaryTint;
      case AppChipTone.success:
        background = palette.primaryTint;
        foreground = palette.onPrimaryTint;
      case AppChipTone.warning:
        background = palette.warningTint;
        foreground = palette.onWarningTint;
      case AppChipTone.danger:
        background = palette.dangerTint;
        foreground = palette.onDangerTint;
      case AppChipTone.outline:
        background = Colors.transparent;
        foreground = palette.muted;
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? 8 : 10,
        vertical: dense ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: tone == AppChipTone.outline
            ? Border.all(color: palette.line)
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: dense ? 12 : 13, color: foreground),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: context.texts.labelSmall?.copyWith(
              color: foreground,
              fontSize: dense ? 10.5 : 11.5,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }
}
