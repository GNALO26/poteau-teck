import 'package:url_launcher/url_launcher.dart';

/// Normalisation des numéros béninois pour les appels et WhatsApp.
abstract final class ContactLinks {
  static String digits(String? value) =>
      (value ?? '').replaceAll(RegExp('[^0-9]'), '');

  /// Numéro international pour wa.me : +229 ajouté si absent.
  static String whatsappNumber(String? value) {
    String number = digits(value);
    if (number.startsWith('00')) number = number.substring(2);
    if (number.isEmpty) return '';
    if (number.startsWith('229')) return number;
    return '229$number';
  }

  static Uri? phoneUri(String? value) {
    final String number = (value ?? '').replaceAll(RegExp('[^0-9+]'), '');
    if (number.isEmpty) return null;
    return Uri(scheme: 'tel', path: number);
  }

  static Uri? whatsappUri(String? value, {String? message}) {
    final String number = whatsappNumber(value);
    if (number.isEmpty) return null;
    return Uri.https(
      'wa.me',
      '/$number',
      message == null || message.trim().isEmpty
          ? null
          : <String, String>{'text': message},
    );
  }

  static Future<bool> openPhone(String? value) async {
    final Uri? uri = phoneUri(value);
    if (uri == null) return false;
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  static Future<bool> openWhatsApp(String? value, {String? message}) async {
    final Uri? uri = whatsappUri(value, message: message);
    if (uri == null) return false;
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
