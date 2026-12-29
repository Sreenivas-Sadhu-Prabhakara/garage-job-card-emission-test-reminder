import 'package:flutter_test/flutter_test.dart';
import 'package:garage_jobcard/domain/jobcard.dart';

void main() {
  group('LineItem', () {
    test('a zero or negative amount is rejected', () {
      expect(
        () => LineItem(description: 'x', kind: LineKind.part, amountMinor: 0),
        throwsArgumentError,
      );
      expect(
        () =>
            LineItem(description: 'x', kind: LineKind.labour, amountMinor: -1),
        throwsArgumentError,
      );
    });
  });

  group('derived totals (never stored)', () {
    JobCard card(List<LineItem> items) => JobCard(
      id: 'j1',
      vehicleId: 'v1',
      status: CardStatus.open,
      createdAt: DateTime(2026, 12, 29),
      items: items,
    );

    test('parts, labour and grand total are exact sums of the lines', () {
      final c = card([
        LineItem(
          description: 'Oil filter',
          kind: LineKind.part,
          amountMinor: 35000,
        ),
        LineItem(
          description: 'Engine oil',
          kind: LineKind.part,
          amountMinor: 120050,
        ),
        LineItem(
          description: 'Service',
          kind: LineKind.labour,
          amountMinor: 50000,
        ),
      ]);
      // Hand calc: parts 350.00 + 1200.50 = 1550.50; labour 500.00;
      // grand 2050.50.
      expect(c.partsTotal, 155050);
      expect(c.labourTotal, 50000);
      expect(c.grandTotal, 205050);
    });

    test('an empty card totals zero', () {
      expect(card(const []).grandTotal, 0);
    });
  });

  group('JSON round-trip', () {
    test('preserves status, odometer, items and correction link', () {
      final c = JobCard(
        id: 'j2',
        vehicleId: 'v1',
        status: CardStatus.closed,
        createdAt: DateTime(2026, 12, 1, 9, 30),
        closedAt: DateTime(2026, 12, 1, 11, 0),
        odometerKm: 23450,
        complaints: 'noise',
        workDone: 'replaced bearing',
        items: [
          LineItem(
            description: 'Bearing',
            kind: LineKind.part,
            amountMinor: 80000,
          ),
        ],
        correctsCardId: 'j1',
      );
      final back = JobCard.fromJson(c.toJson())!;
      expect(back.status, CardStatus.closed);
      expect(back.odometerKm, 23450);
      expect(back.grandTotal, 80000);
      expect(back.correctsCardId, 'j1');
      expect(back.closedAt, c.closedAt);
    });

    test('a line with a bad amount is dropped on read', () {
      final raw = {
        'id': 'j3',
        'vehicleId': 'v1',
        'status': 'open',
        'createdAt': DateTime(2026, 12, 1).toIso8601String(),
        'items': [
          {'description': 'ok', 'kind': 'part', 'amount': 100},
          {'description': 'bad', 'kind': 'part', 'amount': -5},
          {'description': 'bad2', 'kind': 'part', 'amount': 'x'},
        ],
      };
      final back = JobCard.fromJson(raw)!;
      expect(back.items, hasLength(1));
      expect(back.grandTotal, 100);
    });
  });
}
