import 'package:intl/intl.dart';

class AppDateUtils {
  AppDateUtils._();

  static final DateFormat _isoDate = DateFormat('yyyy-MM-dd');
  static final DateFormat displayShort = DateFormat('dd MMM');
  static final DateFormat displayMedium = DateFormat('dd MMM yyyy');
  static final DateFormat displaySlash = DateFormat('dd/MM/yyyy');
  static final DateFormat displayMonthYear = DateFormat('MMMM yyyy');
  static final DateFormat displayDateTime = DateFormat('dd MMM yyyy, hh:mm a');
  static final DateFormat displayWeekday = DateFormat('EEE, dd MMM yyyy');

  static String toIsoDate(DateTime date) {
    return _isoDate.format(DateTime(date.year, date.month, date.day));
  }

  static DateTime parseDate(String iso) {
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return dateOnly(DateTime.now());
    return DateTime(parsed.year, parsed.month, parsed.day);
  }

  static DateTime dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  static DateTime startOfWeek(DateTime dt) {
    final d = dateOnly(dt);
    return d.subtract(Duration(days: d.weekday - 1));
  }

  static DateTime endOfWeek(DateTime dt) {
    return startOfWeek(dt).add(const Duration(days: 6));
  }

  static DateTime startOfMonth(DateTime dt) => DateTime(dt.year, dt.month, 1);

  static DateTime endOfMonth(DateTime dt) => DateTime(dt.year, dt.month + 1, 0);

  static DateTime startOfYear(DateTime dt) => DateTime(dt.year, 1, 1);

  static DateTime endOfYear(DateTime dt) => DateTime(dt.year, 12, 31);

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static String formatShort(DateTime d) => displayShort.format(d);
  static String formatMedium(DateTime d) => displayMedium.format(d);
  static String formatSlash(DateTime d) => displaySlash.format(d);
  static String formatMonthYear(DateTime d) => displayMonthYear.format(d);
  static String formatDateTime(DateTime d) => displayDateTime.format(d.toLocal());
  static String formatRange(DateTime start, DateTime end) {
    if (isSameDay(start, end)) return displayMedium.format(start);
    return '${displayMedium.format(start)} - ${displayMedium.format(end)}';
  }
}

enum ReportPeriod {
  daily('Daily'),
  weekly('Weekly'),
  monthly('Monthly'),
  yearly('Yearly'),
  custom('Custom Range');

  final String label;
  const ReportPeriod(this.label);

  ({DateTime start, DateTime end}) rangeFor(
    DateTime anchor, {
    DateTime? customStart,
    DateTime? customEnd,
  }) {
    switch (this) {
      case ReportPeriod.daily:
        final d = AppDateUtils.dateOnly(anchor);
        return (start: d, end: d);
      case ReportPeriod.weekly:
        return (
          start: AppDateUtils.startOfWeek(anchor),
          end: AppDateUtils.endOfWeek(anchor),
        );
      case ReportPeriod.monthly:
        return (
          start: AppDateUtils.startOfMonth(anchor),
          end: AppDateUtils.endOfMonth(anchor),
        );
      case ReportPeriod.yearly:
        return (
          start: AppDateUtils.startOfYear(anchor),
          end: AppDateUtils.endOfYear(anchor),
        );
      case ReportPeriod.custom:
        final s = AppDateUtils.dateOnly(customStart ?? anchor);
        final e = AppDateUtils.dateOnly(customEnd ?? anchor);
        return s.isAfter(e) ? (start: e, end: s) : (start: s, end: e);
    }
  }
}
