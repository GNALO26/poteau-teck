import 'dart:math' as math;

import 'package:intl/intl.dart';

/// Dates et calculs métier (format français, fuseau du téléphone).
///
/// Le 21e jour et les retards sont calculés sur l'appareil : ils
/// fonctionnent donc sans internet.
abstract final class AppDate {
  static final DateFormat _short = DateFormat('dd/MM/yyyy', 'fr_FR');
  static final DateFormat _long = DateFormat('EEEE d MMMM yyyy', 'fr_FR');
  static final DateFormat _monthYear = DateFormat('MMMM yyyy', 'fr_FR');
  static final DateFormat _time = DateFormat('HH:mm', 'fr_FR');
  static final DateFormat _dateTime = DateFormat('dd/MM/yyyy à HH:mm', 'fr_FR');
  static final DateFormat _dayMonth = DateFormat('d MMM', 'fr_FR');

  /// jj/MM/aaaa.
  static String format(DateTime? date) =>
      date == null ? '–' : _short.format(date);

  /// « jeudi 29 octobre 2026 » (première lettre en majuscule).
  static String long(DateTime date) => _capitalize(_long.format(date));

  static String monthYear(DateTime date) =>
      _capitalize(_monthYear.format(date));

  static String time(DateTime date) => _time.format(date);

  static String dateTime(DateTime date) => _dateTime.format(date);

  static String dayMonth(DateTime date) => _dayMonth.format(date);

  static String _capitalize(String value) {
    if (value.isEmpty) return value;
    return value[0].toUpperCase() + value.substring(1);
  }

  static DateTime day(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  static DateTime today() => day(DateTime.now());

  static DateTime addDays(DateTime date, int days) {
    return DateTime(date.year, date.month, date.day + days);
  }

  /// Nombre de jours entiers entre deux dates (b − a).
  static int daysBetween(DateTime a, DateTime b) {
    return day(b).difference(day(a)).inDays;
  }

  /// Durée du contrat = retour prévu − départ (jamais négative).
  static int contractDuration(DateTime departure, DateTime plannedReturn) {
    return math.max(0, daysBetween(departure, plannedReturn));
  }

  /// 21e jour = date de la dalle + 21 jours, uniquement si la dalle existe.
  static DateTime? twentyFirstDay(DateTime? slabDate) {
    if (slabDate == null) return null;
    return addDays(slabDate, 21);
  }

  static int daysLate(DateTime plannedReturn, DateTime now) {
    return math.max(0, daysBetween(plannedReturn, now));
  }

  static bool sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static bool sameMonth(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month;

  static bool sameYear(DateTime a, DateTime b) => a.year == b.year;

  static bool isBetween(DateTime date, DateTime start, DateTime end) {
    final DateTime d = day(date);
    return !d.isBefore(day(start)) && !d.isAfter(day(end));
  }

  static DateTime startOfMonth(DateTime date) =>
      DateTime(date.year, date.month, 1);

  static DateTime endOfMonth(DateTime date) =>
      DateTime(date.year, date.month + 1, 0);

  static DateTime startOfYear(DateTime date) => DateTime(date.year, 1, 1);

  static DateTime endOfYear(DateTime date) => DateTime(date.year, 12, 31);

  /// « 1 j », « 24 j ».
  static String durationLabel(int days) => '$days j';

  /// « 3 j de retard », « Aujourd'hui »…
  static String lateLabel(DateTime plannedReturn, DateTime now) {
    final int days = daysLate(plannedReturn, now);
    if (days == 0) return 'Retour aujourd\'hui';
    return '$days j de retard';
  }
}
