import 'package:intl/intl.dart';

class AppFormat {
  AppFormat._();

  static final NumberFormat _inr = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  static final NumberFormat _inrDecimals = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  static final DateFormat _date = DateFormat('dd MMM yyyy');
  static final DateFormat _dateShort = DateFormat('dd MMM');
  static final DateFormat _dateTime = DateFormat('dd MMM yyyy, hh:mm a');
  static final DateFormat _time = DateFormat('hh:mm a');

  static String inr(num value, {bool decimals = false}) {
    final rounded = value.toDouble();
    if (!decimals && (rounded - rounded.round()).abs() < 0.01) {
      return _inr.format(rounded.round());
    }
    return decimals ? _inrDecimals.format(rounded) : _inrDecimals.format(rounded);
  }

  static String inrExact(num value) => _inrDecimals.format(value.toDouble());

  static String inrWhole(num value) => _inr.format(value.round());

  static String date(DateTime dt) => _date.format(dt);
  static String dateShort(DateTime dt) => _dateShort.format(dt);
  static String dateTime(DateTime dt) => _dateTime.format(dt);
  static String time(DateTime dt) => _time.format(dt);

  /// Formats any [DateTime] as ISO-8601 in India Standard Time (IST, UTC+05:30),
  /// e.g. `2026-12-29T16:14:41.123+05:30` (Chandigarh).
  static String istIso(DateTime dt) {
    final ist = dt.toUtc().add(const Duration(hours: 5, minutes: 30));
    final y = ist.year.toString().padLeft(4, '0');
    final mo = ist.month.toString().padLeft(2, '0');
    final d = ist.day.toString().padLeft(2, '0');
    final h = ist.hour.toString().padLeft(2, '0');
    final mi = ist.minute.toString().padLeft(2, '0');
    final s = ist.second.toString().padLeft(2, '0');
    final ms = ist.millisecond.toString().padLeft(3, '0');
    return '$y-$mo-${d}T$h:$mi:$s.$ms+05:30';
  }

  static String weight(double grams) {
    if (grams <= 0) return '-';
    return '${grams.toStringAsFixed(grams % 1 == 0 ? 0 : 2)} g';
  }

  static String percent(double value) {
    return '${value.toStringAsFixed(value % 1 == 0 ? 0 : 2)}%';
  }

  static String csvCell(String raw) {
    final escaped = raw.replaceAll('"', '""');
    if (escaped.contains(',') || escaped.contains('"') || escaped.contains('\n')) {
      return '"$escaped"';
    }
    return escaped;
  }

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
