import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../data/services/stock_service.dart';

/// Barre de disponibilité, avec code couleur automatique.
class StockBar extends StatelessWidget {
  const StockBar({
    super.key,
    required this.level,
    this.height = 8,
    this.showCaption = false,
  });

  final StockLevel level;
  final double height;
  final bool showCaption;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final Color color = level.isOut
        ? palette.danger
        : level.isLow
            ? palette.warning
            : palette.primary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double width = constraints.maxWidth * level.ratio;
            return ClipRRect(
              borderRadius: BorderRadius.circular(height / 2),
              child: Stack(
                children: <Widget>[
                  Container(height: height, color: palette.lineSoft),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 350),
                    curve: Curves.easeOutCubic,
                    width: width,
                    height: height,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(height / 2),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        if (showCaption) ...<Widget>[
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                '${level.available} disponible${level.available > 1 ? 's' : ''}',
                style: context.texts.bodySmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '${level.rented} loué${level.rented > 1 ? 's' : ''}'
                '${level.sold > 0 ? ' · ${level.sold} vendu${level.sold > 1 ? 's' : ''}' : ''}',
                style: context.texts.bodySmall?.copyWith(color: palette.muted),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
