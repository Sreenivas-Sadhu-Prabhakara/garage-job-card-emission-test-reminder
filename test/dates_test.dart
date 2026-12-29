import 'package:flutter_test/flutter_test.dart';
import 'package:garage_jobcard/domain/dates.dart';

void main() {
  group('Day parsing and formatting', () {
    test('valid and invalid ISO dates', () {
      expect(Day.tryParse('2026-12-29'), const Day(2026, 12, 29));
      expect(Day.tryParse('2026-02-30'), isNull); // no 30 Feb
      expect(Day.tryParse('2026-13-01'), isNull);
      expect(Day.tryParse('not a date'), isNull);
      expect(Day.tryParse(null), isNull);
    });

    test('round-trips through ISO', () {
      const d = Day(2024, 2, 29);
      expect(Day.tryParse(d.toIso()), d);
      expect(d.display, '29 Feb 2024');
    });
  });

  group('addMonths / addYears clamp the day', () {
    test('30 Nov + 3 months lands on the last day of February', () {
      expect(const Day(2026, 11, 30).addMonths(3), const Day(2027, 2, 28));
    });

    test('29 Feb + 1 year lands on 28 Feb in a common year', () {
      expect(const Day(2024, 2, 29).addYears(1), const Day(2025, 2, 28));
    });

    test('adding whole years crosses the year boundary', () {
      expect(const Day(2026, 12, 29).addMonths(36), const Day(2029, 12, 29));
      expect(const Day(2026, 12, 29).addMonths(6), const Day(2027, 6, 29));
    });
  });

  group('daysUntil', () {
    test('future is positive, past is negative', () {
      expect(const Day(2026, 12, 29).daysUntil(const Day(2026, 12, 31)), 2);
      expect(const Day(2026, 12, 29).daysUntil(const Day(2026, 12, 29)), 0);
      expect(const Day(2026, 12, 29).daysUntil(const Day(2026, 12, 28)), -1);
    });
  });

  group('wholeYearsBetween', () {
    test('counts only completed years from first registration', () {
      expect(
        wholeYearsBetween(const Day(2020, 3, 15), const Day(2026, 12, 29)),
        6,
      );
      expect(
        wholeYearsBetween(const Day(2019, 1, 1), const Day(2026, 12, 29)),
        7,
      );
      // Anniversary not yet reached.
      expect(
        wholeYearsBetween(const Day(2020, 3, 15), const Day(2021, 3, 14)),
        0,
      );
      expect(
        wholeYearsBetween(const Day(2020, 3, 15), const Day(2021, 3, 15)),
        1,
      );
      // "to" before "from".
      expect(
        wholeYearsBetween(const Day(2020, 3, 15), const Day(2019, 1, 1)),
        0,
      );
    });
  });
}
