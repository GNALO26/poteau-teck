import 'package:intl/intl.dart';

/// Montants en FCFA entiers : aucun centime, aucune décimale.
///
/// Les espaces produits par intl (fines insécables) sont normalisés en
/// espaces simples pour rester lisibles dans tous les contextes et dans le PDF.
final NumberFormat _decimal = NumberFormat.decimalPattern('fr_FR');

String formatNumber(num value) {
  return _decimal.format(value).replaceAll(' ', ' ').replaceAll(' ', ' ');
}

/// « 279 000 FCFA ».
String formatFcfa(int value) => '${formatNumber(value)} FCFA';

/// Version compacte pour les très grands montants : « 1,2 M FCFA ».
String formatFcfaCompact(int value) {
  if (value.abs() >= 1000000) {
    final double millions = value / 1000000;
    final String text = millions.toStringAsFixed(millions >= 10 ? 0 : 1);
    return '${text.replaceAll('.', ',')} M FCFA';
  }
  return formatFcfa(value);
}

/// Extrait un entier d'une saisie libre (« 50 000 », « 50000 F »).
int parseAmount(String input) {
  final String digits = input.replaceAll(RegExp('[^0-9]'), '');
  if (digits.isEmpty) return 0;
  return int.tryParse(digits) ?? 0;
}

/// Saisie d'un montant : chiffres uniquement, sans zéro inutile en tête.
String amountToInput(int? value) => value == null || value == 0 ? '' : '$value';
