import 'package:flutter_test/flutter_test.dart';
import 'package:garage_jobcard/domain/dates.dart';
import 'package:garage_jobcard/domain/puc.dart';

void main() {
  const r = PucRuleSet.defaults;

  group(
    'suggestValidityMonths — every branch of the CMVR 16th-amendment table',
    () {
      test('BS-I/II/III are 3 months at any age', () {
        for (final s in [BsStage.bs1, BsStage.bs2, BsStage.bs3]) {
          expect(suggestValidityMonths(r, s, VehicleClass.private, 0), 3);
          expect(suggestValidityMonths(r, s, VehicleClass.transport, 15), 3);
        }
      });

      test('BS-IV is 6 months at any age', () {
        expect(
          suggestValidityMonths(r, BsStage.bs4, VehicleClass.private, 2),
          6,
        );
        expect(
          suggestValidityMonths(r, BsStage.bs4, VehicleClass.transport, 12),
          6,
        );
      });

      test(
        'BS-VI private: 36 / 12 / 6 by age bucket, boundaries inclusive',
        () {
          expect(
            suggestValidityMonths(r, BsStage.bs6, VehicleClass.private, 0),
            36,
          );
          expect(
            suggestValidityMonths(r, BsStage.bs6, VehicleClass.private, 6),
            36,
          );
          expect(
            suggestValidityMonths(r, BsStage.bs6, VehicleClass.private, 7),
            12,
          );
          expect(
            suggestValidityMonths(r, BsStage.bs6, VehicleClass.private, 10),
            12,
          );
          expect(
            suggestValidityMonths(r, BsStage.bs6, VehicleClass.private, 11),
            6,
          );
        },
      );

      test('BS-VI transport: 24 / 12 / 6 by age bucket', () {
        expect(
          suggestValidityMonths(r, BsStage.bs6, VehicleClass.transport, 6),
          24,
        );
        expect(
          suggestValidityMonths(r, BsStage.bs6, VehicleClass.transport, 10),
          12,
        );
        expect(
          suggestValidityMonths(r, BsStage.bs6, VehicleClass.transport, 11),
          6,
        );
      });

      test('unknown stage yields no suggestion', () {
        expect(
          suggestValidityMonths(r, BsStage.unknown, VehicleClass.private, 3),
          isNull,
        );
      });
    },
  );

  group('suggestNextExpiry', () {
    test('worked example: BS-VI private car, 6 years old, renewed today', () {
      // Hand calc: first registered 2020-03-15, issued 2026-12-29.
      // Age = 6 whole years -> private "up to 6" bucket -> 36 months.
      // No current expiry, so it runs from the issue date.
      // 2026-12-29 + 36 months = 2029-12-29.
      final next = suggestNextExpiry(
        r,
        stage: BsStage.bs6,
        cls: VehicleClass.private,
        firstRegistration: const Day(2020, 3, 15),
        issueDay: const Day(2026, 12, 29),
      );
      expect(next, const Day(2029, 12, 29));
    });

    test('ten-day grace runs the new validity from the old expiry', () {
      // Renewed 7 days before the old expiry (within the 10-day grace):
      // start from the old expiry 2027-01-05, +36 months = 2030-01-05.
      final withGrace = suggestNextExpiry(
        r,
        stage: BsStage.bs6,
        cls: VehicleClass.private,
        firstRegistration: const Day(2024, 1, 1),
        issueDay: const Day(2026, 12, 29),
        currentExpiry: const Day(2027, 1, 5),
      );
      expect(withGrace, const Day(2030, 1, 5));

      // Renewed 26 days before expiry (outside the grace): from the issue date.
      final noGrace = suggestNextExpiry(
        r,
        stage: BsStage.bs6,
        cls: VehicleClass.private,
        firstRegistration: const Day(2024, 1, 1),
        issueDay: const Day(2026, 12, 10),
        currentExpiry: const Day(2027, 1, 5),
      );
      expect(noGrace, const Day(2029, 12, 10));
    });

    test('unknown stage suggests nothing', () {
      expect(
        suggestNextExpiry(
          r,
          stage: BsStage.unknown,
          cls: VehicleClass.private,
          firstRegistration: const Day(2020, 1, 1),
          issueDay: const Day(2026, 12, 29),
        ),
        isNull,
      );
    });
  });

  group('rule set is editable and round-trips', () {
    test('defaults start unconfirmed and carry their source', () {
      expect(r.confirmedByUser, isFalse);
      expect(PucRuleSet.source, contains('Sixteenth Amendment'));
    });

    test('toJson / fromJson preserve an edited, confirmed rule set', () {
      final edited = r.copyWith(bs4Months: 12, confirmedByUser: true);
      final back = PucRuleSet.fromJson(edited.toJson());
      expect(back.bs4Months, 12);
      expect(back.confirmedByUser, isTrue);
      expect(back.bs6Private.upToYoungMonths, 36);
    });
  });
}
