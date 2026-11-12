import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

class SegmentOption<T> {
  const SegmentOption({
    required this.value,
    required this.label,
    this.badge,
  });

  final T value;
  final String label;
  final String? badge;
}

/// Contrôle segmenté arrondi, pensé pour le pouce.
class AppSegmented<T> extends StatelessWidget {
  const AppSegmented({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.scrollable = false,
  });

  final List<SegmentOption<T>> options;
  final T value;
  final ValueChanged<T> onChanged;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    final List<Widget> children = options.map((SegmentOption<T> option) {
      final bool selected = option.value == value;
      final Color foreground =
          selected ? Theme.of(context).colorScheme.onPrimary : palette.muted;

      final Widget ink = InkWell(
        onTap: () {
          if (!selected) onChanged(option.value);
        },
        borderRadius: BorderRadius.circular(11),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected ? palette.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Text(
                option.label,
                style: context.texts.labelMedium?.copyWith(
                  color: foreground,
                  fontSize: 13,
                ),
              ),
              if (option.badge != null) ...<Widget>[
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: selected
                        ? Theme.of(context)
                            .colorScheme
                            .onPrimary
                            .withOpacity(0.16)
                        : palette.lineSoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    option.badge!,
                    style: context.texts.labelSmall?.copyWith(
                      color: foreground,
                      fontSize: 10.5,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      );

      final Widget item = Semantics(
        container: true,
        button: true,
        selected: selected,
        label: option.badge == null
            ? option.label
            : '${option.label}, ${option.badge}',
        onTap: () {
          if (!selected) onChanged(option.value);
        },
        excludeSemantics: true,
        child: ink,
      );

      if (scrollable) return item;
      return Expanded(child: item);
    }).toList();

    final Widget row = scrollable
        ? SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                for (int i = 0; i < children.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(width: 4),
                  children[i],
                ],
              ],
            ),
          )
        : Row(
            children: <Widget>[
              for (int i = 0; i < children.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: 4),
                children[i],
              ],
            ],
          );

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: palette.line),
      ),
      child: row,
    );
  }
}
