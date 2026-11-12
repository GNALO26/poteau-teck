import 'package:flutter/services.dart';

/// Formatteurs de saisie partagés par les formulaires.
abstract final class AppInput {
  static final List<TextInputFormatter> amount = <TextInputFormatter>[
    FilteringTextInputFormatter.digitsOnly,
  ];

  static final List<TextInputFormatter> phone = <TextInputFormatter>[
    FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]')),
  ];

  static final List<TextInputFormatter> code = <TextInputFormatter>[
    FilteringTextInputFormatter.digitsOnly,
    LengthLimitingTextInputFormatter(8),
  ];
}

/// Validateurs de formulaires, messages en français.
abstract final class AppValidators {
  static String? required(String? value,
      {String message = 'Champ obligatoire'}) {
    if (value == null || value.trim().isEmpty) return message;
    return null;
  }

  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final RegExp regex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    if (!regex.hasMatch(value.trim())) return 'Adresse e-mail invalide';
    return null;
  }

  static String? phone(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final String digits = value.replaceAll(RegExp('[^0-9]'), '');
    if (digits.length < 8) return 'Numéro de téléphone trop court';
    return null;
  }

  static String? code(String? value) {
    if (value == null || value.isEmpty) return 'Saisissez votre code';
    if (value.length < 4) return 'Le code doit contenir au moins 4 chiffres';
    return null;
  }
}
