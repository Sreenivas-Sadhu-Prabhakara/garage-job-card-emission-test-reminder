/// Dates, written and calculated the way a garage counter needs them.
///
/// Hand-rolled and English-only rather than pulling in a localisation or date
/// package: the app shows a day and a month and adds whole months and years,
/// and a dependency has to earn its place.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

/// Short month names, January first.
const List<String> monthNames = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// A plain calendar day, with no time-of-day and no time zone.
///
/// Expiry and renewal dates are printed on paper as a day, not an instant, so
/// the app stores and compares them as days. Mixing a wall-calendar date with
/// a timestamp is how "today" drifts across midnight; keeping them separate is
/// trap #4 ("recording time and the event date are separate fields") in the
/// build brief.
class Day implements Comparable<Day> {
  const Day(this.year, this.month, this.day);

  final int year;
  final int month;
  final int day;

  /// The wall-calendar day [at] falls on, in its own (local) time zone.
  factory Day.from(DateTime at) => Day(at.year, at.month, at.day);

  /// Parses `YYYY-MM-DD`, or returns `null` if it is not a real date.
  static Day? tryParse(String? iso) {
    if (iso == null) return null;
    final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(iso.trim());
    if (m == null) return null;
    final y = int.parse(m.group(1)!);
    final mo = int.parse(m.group(2)!);
    final d = int.parse(m.group(3)!);
    if (mo < 1 || mo > 12) return null;
    if (d < 1 || d > _daysInMonth(y, mo)) return null;
    return Day(y, mo, d);
  }

  /// `YYYY-MM-DD`, for storage and export.
  String toIso() =>
      '${year.toString().padLeft(4, '0')}-'
      '${month.toString().padLeft(2, '0')}-'
      '${day.toString().padLeft(2, '0')}';

  /// `10 Jan 2026`.
  String get display => '$day ${monthNames[month - 1]} $year';

  /// A single integer naming the day, so two days can be compared and
  /// subtracted without any time-zone arithmetic.
  int get _ordinal =>
      DateTime.utc(year, month, day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;

  /// Whole calendar days from `this` to [other] (negative when [other] is in
  /// the past).
  int daysUntil(Day other) => other._ordinal - _ordinal;

  /// This day plus [months] whole calendar months, clamping the day to the end
  /// of the target month (30 Nov + 3 months = 28/29 Feb).
  Day addMonths(int months) {
    final total = (year * 12 + (month - 1)) + months;
    final y = total ~/ 12;
    final mo = total % 12 + 1;
    final d = day <= _daysInMonth(y, mo) ? day : _daysInMonth(y, mo);
    return Day(y, mo, d);
  }

  /// This day plus [years] whole years, clamping 29 Feb to 28 Feb in a common
  /// year.
  Day addYears(int years) => addMonths(years * 12);

  @override
  int compareTo(Day other) => _ordinal.compareTo(other._ordinal);

  bool operator <(Day other) => compareTo(other) < 0;
  bool operator <=(Day other) => compareTo(other) <= 0;
  bool operator >(Day other) => compareTo(other) > 0;
  bool operator >=(Day other) => compareTo(other) >= 0;

  @override
  bool operator ==(Object other) =>
      other is Day &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => toIso();
}

int _daysInMonth(int year, int month) {
  const lengths = <int>[31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
  if (month == 2 && _isLeap(year)) return 29;
  return lengths[month - 1];
}

bool _isLeap(int year) => year % 4 == 0 && (year % 100 != 0 || year % 400 == 0);

/// Whole completed years between [from] and [to] (the age "from first
/// registration" the PUC table uses). Returns 0 when [to] is before [from].
int wholeYearsBetween(Day from, Day to) {
  if (to < from) return 0;
  var years = to.year - from.year;
  // Not yet reached the anniversary this year → one fewer whole year.
  if (to.month < from.month || (to.month == from.month && to.day < from.day)) {
    years -= 1;
  }
  return years < 0 ? 0 : years;
}

/// `YYYY-MM-DD HH:MM`, the full timestamp an action was recorded at. Kept
/// separate from the calendar dates above.
String formatTimestamp(DateTime at) {
  final y = at.year.toString().padLeft(4, '0');
  final mo = at.month.toString().padLeft(2, '0');
  final d = at.day.toString().padLeft(2, '0');
  final h = at.hour.toString().padLeft(2, '0');
  final mi = at.minute.toString().padLeft(2, '0');
  return '$y-$mo-$d $h:$mi';
}
