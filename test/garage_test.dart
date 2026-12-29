import 'package:flutter_test/flutter_test.dart';
import 'package:garage_jobcard/domain/dates.dart';
import 'package:garage_jobcard/domain/garage.dart';
import 'package:garage_jobcard/domain/jobcard.dart';

JobCard closed(
  String id,
  String vehicleId,
  DateTime closedAt, {
  int? odo,
  String? corrects,
}) => JobCard(
  id: id,
  vehicleId: vehicleId,
  status: CardStatus.closed,
  createdAt: closedAt,
  closedAt: closedAt,
  odometerKm: odo,
  correctsCardId: corrects,
);

void main() {
  const vehicle = Vehicle(id: 'v1', registration: 'KA 01 AB 1234');

  group('registration matching', () {
    test('finds a vehicle by a differently-spaced plate', () {
      const g = Garage(vehicles: [vehicle]);
      expect(g.vehicleByRegistration('ka01ab1234')?.id, 'v1');
      expect(g.vehicleByRegistration('KA-01-AB-1234')?.id, 'v1');
      expect(g.vehicleByRegistration('KA01AB9999'), isNull);
    });
  });

  group('supersede is derived from the correcting card', () {
    final c1 = closed('j1', 'v1', DateTime(2026, 12, 1), odo: 10000);
    final c2 = closed(
      'j2',
      'v1',
      DateTime(2026, 12, 10),
      odo: 10020,
      corrects: 'j1',
    );

    test('the original is marked superseded, the correction is not', () {
      final g = Garage(vehicles: const [vehicle], cards: [c1, c2]);
      expect(g.isSuperseded('j1'), isTrue);
      expect(g.isSuperseded('j2'), isFalse);
    });

    test('latest service ignores the superseded card (trap #16: order-free)', () {
      final inOrder = Garage(vehicles: const [vehicle], cards: [c1, c2]);
      final reversed = Garage(vehicles: const [vehicle], cards: [c2, c1]);
      // Whatever order the cards were stored in, the latest live service is j2.
      expect(inOrder.latestServiceFor('v1')?.id, 'j2');
      expect(reversed.latestServiceFor('v1')?.id, 'j2');
      expect(inOrder.lastServiceDay('v1'), const Day(2026, 12, 10));
      expect(reversed.lastServiceDay('v1'), const Day(2026, 12, 10));
      expect(inOrder.lastOdometer('v1'), 10020);
      expect(reversed.lastOdometer('v1'), 10020);
      expect(inOrder.supersededCardIds, reversed.supersededCardIds);
    });
  });

  group('cards ordering and open draft', () {
    test('cardsFor is newest first; one open draft at a time', () {
      final older = closed('j1', 'v1', DateTime(2026, 11, 1));
      final newer = closed('j2', 'v1', DateTime(2026, 12, 1));
      final draft = JobCard(
        id: 'j3',
        vehicleId: 'v1',
        status: CardStatus.open,
        createdAt: DateTime(2026, 12, 20),
      );
      final g = Garage(vehicles: const [vehicle], cards: [older, newer, draft]);
      expect(g.cardsFor('v1').first.id, 'j3'); // open draft is the newest
      expect(g.cardsFor('v1')[1].id, 'j2');
      expect(g.openCardFor('v1')?.id, 'j3');
      // The open draft is not counted as the last completed service.
      expect(g.latestServiceFor('v1')?.id, 'j2');
    });
  });

  group('storage round-trip drops dangling records', () {
    test('a card for a missing vehicle is dropped, a good book survives', () {
      final g = Garage(
        vehicles: const [vehicle],
        cards: [
          closed('j1', 'v1', DateTime(2026, 12, 1)),
          closed('j2', 'ghost', DateTime(2026, 12, 2)),
        ],
      );
      final back = Garage.fromJson(g.toJson());
      expect(back.vehicles, hasLength(1));
      expect(back.cards, hasLength(1));
      expect(back.cards.single.id, 'j1');
    });
  });
}
