import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/utils/modal_visibility.dart';

Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirmer',
  String cancelLabel = 'Annuler',
  bool danger = false,
  IconData? icon,
}) async {
  final AppPalette palette = context.palette;
  final Color accent = danger ? palette.danger : palette.primary;

  final bool? result = await trackModal<bool>(
    () => showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          icon: Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: danger ? palette.dangerTint : palette.primaryTint,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(
              icon ??
                  (danger
                      ? Icons.warning_amber_rounded
                      : Icons.help_outline_rounded),
              color: danger ? palette.onDangerTint : palette.onPrimaryTint,
              size: 28,
            ),
          ),
          title: Text(title, textAlign: TextAlign.center),
          content: Text(message, textAlign: TextAlign.center),
          actionsAlignment: MainAxisAlignment.center,
          actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          actions: <Widget>[
            OutlinedButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(cancelLabel),
            ),
            FilledButton(
              style: danger
                  ? FilledButton.styleFrom(backgroundColor: accent)
                  : null,
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(confirmLabel),
            ),
          ],
        );
      },
    ),
  );

  return result ?? false;
}

Future<void> showMessageDialog(
  BuildContext context, {
  required String title,
  required String message,
  String closeLabel = 'Compris',
}) {
  return trackModal<void>(
    () => showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        final AppPalette palette = context.palette;
        return AlertDialog(
          icon: Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: palette.primaryTint,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(
              Icons.info_outline_rounded,
              color: palette.onPrimaryTint,
              size: 28,
            ),
          ),
          title: Text(title, textAlign: TextAlign.center),
          content: Text(message, textAlign: TextAlign.center),
          actionsAlignment: MainAxisAlignment.center,
          actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          actions: <Widget>[
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(closeLabel),
            ),
          ],
        );
      },
    ),
  );
}

void showAppSnackBar(
  BuildContext context,
  String message, {
  bool isError = false,
  bool isSuccess = false,
  SnackBarAction? action,
}) {
  final AppPalette palette = context.palette;
  final Color background = isError
      ? palette.danger
      : isSuccess
          ? palette.primaryDeep
          : Theme.of(context).snackBarTheme.backgroundColor ??
              (Theme.of(context).brightness == Brightness.dark
                  ? AppColors.paperOnDark
                  : AppColors.ink);
  final Color foreground = isError || isSuccess
      ? Colors.white
      : (Theme.of(context).brightness == Brightness.dark
          ? AppColors.ink
          : AppColors.paperOnDark);

  final bool wideScreen = MediaQuery.sizeOf(context).width >= 1024;
  final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      width: wideScreen ? 460 : null,
      backgroundColor: background,
      content: Row(
        children: <Widget>[
          Icon(
            isError
                ? Icons.error_outline_rounded
                : isSuccess
                    ? Icons.check_circle_outline_rounded
                    : Icons.info_outline_rounded,
            color: foreground,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: context.texts.bodyMedium?.copyWith(
                color: foreground,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
      action: action,
      duration: const Duration(seconds: 3, milliseconds: 400),
    ),
  );
}
