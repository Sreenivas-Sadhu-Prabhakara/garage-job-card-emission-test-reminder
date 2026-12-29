import 'package:flutter_test/flutter_test.dart';
import 'package:garage_jobcard/domain/money.dart';

void main() {
  group('parseMoneyInput — plain and decimal', () {
    test('whole and decimal amounts', () {
      expect(parseMoneyInput('350', grouping: DigitGrouping.indian), 35000);
      expect(parseMoneyInput('350.50', grouping: DigitGrouping.indian), 35050);
      expect(parseMoneyInput('0.05', grouping: DigitGrouping.indian), 5);
      expect(
        parseMoneyInput('\u20b9200', grouping: DigitGrouping.indian),
        20000,
      );
      expect(parseMoneyInput('Rs 200', grouping: DigitGrouping.indian), 20000);
      expect(parseMoneyInput('200/-', grouping: DigitGrouping.indian), 20000);
    });

    test('a one-digit fraction pads to two places', () {
      expect(parseMoneyInput('12.5', grouping: DigitGrouping.indian), 1250);
    });

    test('a fraction longer than two places is rejected, not rounded', () {
      expect(
        () => parseMoneyInput('12.345', grouping: DigitGrouping.indian),
        throwsA(isA<MoneyParseError>()),
      );
    });
  });

  group('parseMoneyInput — comma grouping (trap #25)', () {
    test('well-formed Indian grouping is accepted', () {
      expect(
        parseMoneyInput('1,00,000', grouping: DigitGrouping.indian),
        10000000,
      );
      expect(parseMoneyInput('1,234', grouping: DigitGrouping.indian), 123400);
      expect(
        parseMoneyInput('12,34,567', grouping: DigitGrouping.indian),
        1234567 * 100,
      );
    });

    test('well-formed western grouping is accepted', () {
      expect(
        parseMoneyInput('100,000', grouping: DigitGrouping.western),
        10000000,
      );
      expect(
        parseMoneyInput('1,234,567', grouping: DigitGrouping.western),
        123456700,
      );
    });

    test('a decimal comma is rejected, not read as a fraction', () {
      // "80,50" must never silently become 8050 or 80.50.
      expect(
        () => parseMoneyInput('80,50', grouping: DigitGrouping.western),
        throwsA(isA<MoneyParseError>()),
      );
      expect(
        () => parseMoneyInput('80,50', grouping: DigitGrouping.indian),
        throwsA(isA<MoneyParseError>()),
      );
    });

    test('a misplaced group is rejected', () {
      expect(
        () => parseMoneyInput('1,2000', grouping: DigitGrouping.western),
        throwsA(isA<MoneyParseError>()),
      );
      // Indian grouping typed where western is expected.
      expect(
        () => parseMoneyInput('1,00,00', grouping: DigitGrouping.indian),
        throwsA(isA<MoneyParseError>()),
      );
      // Western grouping typed where Indian is expected.
      expect(
        () => parseMoneyInput('100,000', grouping: DigitGrouping.indian),
        throwsA(isA<MoneyParseError>()),
      );
    });

    test('empty and rubbish are rejected', () {
      expect(
        () => parseMoneyInput('', grouping: DigitGrouping.indian),
        throwsA(isA<MoneyParseError>()),
      );
      expect(
        () => parseMoneyInput('abc', grouping: DigitGrouping.indian),
        throwsA(isA<MoneyParseError>()),
      );
      expect(
        () => parseMoneyInput('1.2.3', grouping: DigitGrouping.indian),
        throwsA(isA<MoneyParseError>()),
      );
    });
  });

  group('round-trip (trap #25: the tool must read back what it writes)', () {
    test('minorToInputString feeds straight back into the parser', () {
      for (final minor in <int>[0, 5, 100, 35050, 10000000, 123456789]) {
        final text = minorToInputString(minor);
        expect(
          parseMoneyInput(text, grouping: DigitGrouping.indian),
          minor,
          reason: 'round-trip of $minor via "$text"',
        );
        expect(parseMoneyInput(text, grouping: DigitGrouping.western), minor);
      }
    });
  });

  group('formatting and exact summation', () {
    test('Indian vs western grouping', () {
      expect(formatMoney(12345678, Currency.inr), '\u20b91,23,456.78');
      expect(formatMoney(12345678, Currency.php), '\u20b1123,456.78');
      expect(formatMoney(20000, Currency.inr), '\u20b9200');
    });

    test('a long bill sums exactly, no float drift', () {
      // 100 lines of 10.01 each = 1001.00 exactly.
      var total = 0;
      for (var i = 0; i < 100; i++) {
        total += 1001;
      }
      expect(total, 100100);
      expect(minorToDecimalString(total), '1001.00');
    });

    test('an amount over the cap is rejected', () {
      expect(
        () => parseMoneyInput('99999999999', grouping: DigitGrouping.indian),
        throwsA(isA<MoneyParseError>()),
      );
    });
  });
}
