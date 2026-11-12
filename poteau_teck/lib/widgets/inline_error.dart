import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

/// Message d'erreur affiché dans le contenu d'une feuille modale.
/// (Un snackbar serait masqué derrière la feuille.)
class InlineError extends StatelessWidget {
  const InlineError({super.key, this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    if (message == null || message!.trim().isEmpty) {
      return const SizedBox.shrink();
    }
    final AppPalette palette = context.palette;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: palette.dangerTint,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            Icons.error_outline_rounded,
            size: 18,
            color: palette.onDangerTint,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message!,
              style: context.texts.bodySmall?.copyWith(
                color: palette.onDangerTint,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
