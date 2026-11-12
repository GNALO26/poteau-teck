import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/utils/date_utils.dart';
import '../core/utils/modal_visibility.dart';

/// Libellé au-dessus d'un champ, comme sur la maquette validée.
class FieldGroup extends StatelessWidget {
  const FieldGroup({
    super.key,
    required this.label,
    required this.child,
    this.requiredField = false,
    this.helper,
    this.trailing,
  });

  final String label;
  final Widget child;
  final bool requiredField;
  final String? helper;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text.rich(
                TextSpan(
                  text: label,
                  children: <InlineSpan>[
                    if (requiredField)
                      TextSpan(
                        text: ' *',
                        style: TextStyle(color: palette.danger),
                      ),
                  ],
                ),
                style: context.texts.labelMedium?.copyWith(
                  color: palette.muted,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
        const SizedBox(height: 6),
        child,
        if (helper != null) ...<Widget>[
          const SizedBox(height: 5),
          Text(
            helper!,
            style: context.texts.bodySmall?.copyWith(
              color: palette.muted,
              fontSize: 12,
            ),
          ),
        ],
      ],
    );
  }
}

/// Champ date au style des autres champs de saisie.
class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.requiredField = false,
    this.clearable = true,
    this.placeholder = 'Choisir une date',
    this.helper,
    this.firstDate,
    this.lastDate,
    this.enabled = true,
  });

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final bool requiredField;
  final bool clearable;
  final String placeholder;
  final String? helper;
  final DateTime? firstDate;
  final DateTime? lastDate;
  final bool enabled;

  Future<void> _pick(BuildContext context) async {
    final DateTime first = firstDate ?? DateTime(2000);
    final DateTime last = lastDate ?? DateTime(2100);
    DateTime initial = value ?? DateTime.now();
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;

    final DateTime? picked = await trackModal<DateTime>(
      () => showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: first,
        lastDate: last,
        helpText: label,
        cancelText: 'Annuler',
        confirmText: 'Choisir',
        fieldLabelText: label,
      ),
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final bool hasValue = value != null;

    return FieldGroup(
      label: label,
      requiredField: requiredField,
      helper: helper,
      child: InkWell(
        onTap: enabled ? () => _pick(context) : null,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: enabled ? palette.inputFill : palette.lineSoft,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: palette.line),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  hasValue ? AppDate.format(value) : placeholder,
                  style: context.texts.bodyLarge?.copyWith(
                    color: hasValue ? palette.text : palette.muted,
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
              ),
              if (clearable && hasValue && enabled)
                GestureDetector(
                  onTap: () => onChanged(null),
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 8, right: 4),
                    child: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: palette.muted,
                    ),
                  ),
                ),
              Icon(
                Icons.calendar_today_outlined,
                size: 19,
                color: palette.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ligne interrupteur avec titre et description.
class AppSwitchRow extends StatelessWidget {
  const AppSwitchRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.icon,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;

    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: <Widget>[
            if (icon != null) ...<Widget>[
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: palette.primaryTint,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 19, color: palette.onPrimaryTint),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title, style: context.texts.titleSmall),
                  if (subtitle != null) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: context.texts.bodySmall?.copyWith(
                        color: palette.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            Switch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}
