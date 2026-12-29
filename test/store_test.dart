import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:garage_jobcard/data/garage_repository.dart';
import 'package:garage_jobcard/data/garage_store.dart';
import 'package:garage_jobcard/domain/dates.dart';
import 'package:garage_jobcard/domain/garage.dart';
import 'package:garage_jobcard/domain/jobcard.dart';
import 'package:garage_jobcard/domain/reminder_action.dart';

/// An in-memory repository double that behaves like the real one, so the store
/// can be driven without the storage plugin, including across a "restart".
class FakeRepo implements GarageRepositoryLike {
  FakeRepo([this.raw]);
  String? raw;
  bool failSaves = false;

  @override
  LoadResult load() {
    final r = raw;
    if (r == null || r.isEmpty) {
      return const LoadResult(Garage.empty, corrupt: false);
    }
    try {
      final decoded = jsonDecode(r);
      if (decoded is! Map) return const LoadResult(Garage.empty, corrupt: true);
      return LoadResult(Garage.fromJson(decoded), corrupt: false);
    } on FormatException {
      return const LoadResult(Garage.empty, corrupt: true);
    }
  }

  @override
  Future<bool> save(Garage garage) async {
    if (failSaves) return false;
    raw = jsonEncode(garage.toJson());
    return true;
  }

  @override
  Future<bool> clear() async {
    raw = null;
    return true;
  }
}

void main() {
  group('vehicle de-duplication (trap #20)', () {
    test('the same plate typed differently returns the one vehicle', () async {
      final store = GarageStore(FakeRepo());
      final a = await store.addOrGetVehicle(registration: 'KA 01 AB 1234');
      final b = await store.addOrGetVehicle(registration: 'ka01ab1234');
      expect(a.id, b.id);
      expect(store.garage.vehicles, hasLength(1));
    });

    test('updating a plate onto another vehicle is refused', () async {
      final store = GarageStore(FakeRepo());
      await store.addOrGetVehicle(registration: 'KA 01 AB 1111');
      final v2 = await store.addOrGetVehicle(registration: 'KA 01 AB 2222');
      final err = await store.updateVehicle(
        v2.copyWith(registration: 'KA01AB1111'),
      );
      expect(err, isNotNull);
      expect(store.garage.vehicles, hasLength(2));
    });
  });

  group('job cards: closed is immutable, corrections supersede (trap #4)', () {
    test('a closed card cannot be edited or deleted', () async {
      final store = GarageStore(FakeRepo());
      final v = await store.addOrGetVehicle(registration: 'KA 01');
      final draft = await store.openDraftFor(v.id);
      await store.updateDraft(
        draft.copyWith(
          items: [
            LineItem(
              description: 'Oil',
              kind: LineKind.part,
              amountMinor: 35000,
            ),
          ],
        ),
      );
      expect(await store.closeCard(draft.id), isNull);

      final closed = store.garage.cardById(draft.id)!;
      expect(closed.isClosed, isTrue);
      expect(
        await store.updateDraft(closed.copyWith(odometerKm: 999)),
        isNotNull,
      );
      expect(await store.discardDraft(closed.id), isNotNull);
      // Unchanged.
      expect(store.garage.cardById(draft.id)!.odometerKm, isNull);
    });

    test(
      'correcting a closed card makes a superseding draft; original stays',
      () async {
        final store = GarageStore(FakeRepo());
        final v = await store.addOrGetVehicle(registration: 'KA 01');
        final draft = await store.openDraftFor(v.id);
        await store.updateDraft(draft.copyWith(odometerKm: 10000));
        await store.closeCard(draft.id);

        final correction = (await store.correctCard(draft.id))!;
        expect(correction.correctsCardId, draft.id);
        expect(correction.odometerKm, 10000); // pre-filled from the original
        expect(correction.isOpen, isTrue);
        // Original untouched and now marked superseded.
        expect(store.garage.cardById(draft.id)!.isClosed, isTrue);
        expect(store.garage.isSuperseded(draft.id), isTrue);
      },
    );
  });

  group('reminders: prepared vs sent (trap #1)', () {
    test(
      'preparing records prepared, not sent; marking sets sent once',
      () async {
        final store = GarageStore(FakeRepo());
        final v = await store.addOrGetVehicle(registration: 'KA 01');
        const due = Day(2027, 1, 5);
        final a = await store.prepareReminder(
          vehicleId: v.id,
          kind: ReminderKind.expiry,
          dueDate: due,
        );
        expect(a.isSent, isFalse);
        // Preparing again for the same key does not duplicate.
        final a2 = await store.prepareReminder(
          vehicleId: v.id,
          kind: ReminderKind.expiry,
          dueDate: due,
        );
        expect(a2.id, a.id);
        expect(store.garage.reminders, hasLength(1));

        await store.markReminderSent(a.id);
        expect(
          store.garage.reminderFor(v.id, ReminderKind.expiry, due)!.isSent,
          isTrue,
        );
      },
    );
  });

  group('persistence across a restart', () {
    test('a second store on the same storage sees the saved book', () async {
      final repo = FakeRepo();
      final store1 = GarageStore(repo);
      await store1.addOrGetVehicle(
        registration: 'KA 01 AB 1234',
        model: 'Swift',
      );
      final store2 = GarageStore(repo);
      expect(store2.garage.vehicles, hasLength(1));
      expect(store2.garage.vehicles.single.model, 'Swift');
    });

    test(
      'a failed save surfaces an error instead of pretending it saved',
      () async {
        final repo = FakeRepo()..failSaves = true;
        final store = GarageStore(repo);
        await store.addOrGetVehicle(registration: 'KA 01');
        expect(store.saveError, isNotNull);
      },
    );
  });

  group('an unreadable document is refused, not shown empty (trap #23)', () {
    test('corrupt data blocks writes until the user starts fresh', () async {
      final repo = FakeRepo('{ this is not json');
      final store = GarageStore(repo);
      expect(store.dataUnreadable, isTrue);
      expect(store.garage.vehicles, isEmpty);

      // A mutation must not overwrite the damaged file.
      await store.addOrGetVehicle(registration: 'KA 01');
      expect(store.garage.vehicles, isEmpty);
      expect(repo.raw, '{ this is not json');

      // Start fresh clears it and unblocks.
      await store.startFresh();
      expect(store.dataUnreadable, isFalse);
      expect(repo.raw, isNull);
      await store.addOrGetVehicle(registration: 'KA 01');
      expect(store.garage.vehicles, hasLength(1));
    });
  });
}
