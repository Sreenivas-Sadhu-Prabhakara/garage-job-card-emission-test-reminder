import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:garage_jobcard/data/garage_repository.dart';
import 'package:garage_jobcard/data/garage_store.dart';
import 'package:garage_jobcard/domain/dates.dart';
import 'package:garage_jobcard/domain/export.dart';
import 'package:garage_jobcard/domain/garage.dart';
import 'package:garage_jobcard/domain/jobcard.dart';
import 'package:garage_jobcard/domain/money.dart';
import 'package:garage_jobcard/domain/puc.dart';
import 'package:garage_jobcard/domain/reminder.dart';

/// An in-memory repository so the whole workflow can be driven, including a
/// "restart" by re-opening a second store on the same storage.
class _Repo implements GarageRepositoryLike {
  String? raw;
  @override
  LoadResult load() {
    final r = raw;
    if (r == null || r.isEmpty) {
      return const LoadResult(Garage.empty, corrupt: false);
    }
    final decoded = jsonDecode(r);
    return LoadResult(Garage.fromJson(decoded), corrupt: false);
  }

  @override
  Future<bool> save(Garage g) async {
    raw = jsonEncode(g.toJson());
    return true;
  }

  @override
  Future<bool> clear() async {
    raw = null;
    return true;
  }
}

/// This is the tool's main job done once, start to finish, with the numbers
/// checked by hand. It mirrors exactly what the UI does: type amounts through
/// the real parser, close a card, read the total, read the reminder status,
/// export, then re-open the app and confirm the record is still there.
void main() {
  test('garage workflow, checked against a hand calculation', () async {
    final repo = _Repo();
    final store = GarageStore(repo);

    // A real BS-VI private two-wheeler, first registered 2020-03-15.
    final v = await store.addOrGetVehicle(
      registration: 'KA 01 AB 1234',
      model: 'Honda Activa',
      ownerName: 'Asha Rao',
      phone: '+91 98765 43210',
      vehicleClass: VehicleClass.private,
      bsStage: BsStage.bs6,
      firstRegistration: const Day(2020, 3, 15),
      // PUC certificate expired on 20 Dec 2026.
      expiry: const Day(2026, 12, 20),
    );

    // A service job card, with amounts TYPED the way a user types them.
    const grouping = DigitGrouping.indian;
    final draft = await store.openDraftFor(v.id);
    await store.updateDraft(
      draft.copyWith(
        odometerKm: 23450,
        complaints: 'Engine noise at idle',
        workDone: 'General service, oil change',
        items: [
          LineItem(
            description: 'Oil filter',
            kind: LineKind.part,
            amountMinor: parseMoneyInput('350', grouping: grouping),
          ),
          LineItem(
            description: 'Engine oil 1L',
            kind: LineKind.part,
            amountMinor: parseMoneyInput('1,200.50', grouping: grouping),
          ),
          LineItem(
            description: 'Service labour',
            kind: LineKind.labour,
            amountMinor: parseMoneyInput('500', grouping: grouping),
          ),
        ],
      ),
    );
    expect(await store.closeCard(draft.id), isNull);

    // HAND CALC: parts = 350.00 + 1200.50 = 1550.50; labour = 500.00;
    // total = 2050.50  ->  in paise: 155050 + 50000 = 205050.
    final card = store.garage.cardById(draft.id)!;
    expect(card.partsTotal, 155050);
    expect(card.labourTotal, 50000);
    expect(card.grandTotal, 205050);
    expect(formatMoney(card.grandTotal, Currency.inr), '\u20b92,050.50');

    // Reminder as of 29 Dec 2026: the PUC expired on 20 Dec 2026, nine days
    // ago -> OVERDUE (never "ok", never silently clear).
    final now = DateTime(2026, 12, 29, 10);
    final expiry = expiryDueItem(store.garage, v, now);
    expect(expiry.status, DueStatus.overdue);
    expect(expiry.daysUntil, -9);

    // Suggested next PUC expiry if renewed today:
    // age on 2026-12-29 from 2020-03-15 = 6 whole years -> BS-VI private
    // "up to 6 years" bucket -> 36 months. The renewal is after the old
    // expiry, so it runs from the issue date: 2026-12-29 + 36 months.
    // HAND CALC -> 29 Dec 2029.
    final suggestion = suggestNextExpiry(
      store.garage.settings.pucRules,
      stage: v.bsStage,
      cls: v.vehicleClass,
      firstRegistration: v.firstRegistration!,
      issueDay: const Day(2026, 12, 29),
      currentExpiry: v.expiry,
    );
    expect(suggestion, const Day(2029, 12, 29));

    // Export carries the exact total.
    expect(exportCardsCsv(store.garage), contains('2050.50'));

    // "Restart" the app: a second store on the same storage still has it all.
    final store2 = GarageStore(repo);
    final v2 = store2.garage.vehicleByRegistration('ka01ab1234');
    expect(v2, isNotNull);
    expect(store2.garage.cardsFor(v2!.id).first.grandTotal, 205050);

    // Print the worked result for a human to eyeball.
    // ignore: avoid_print
    print(
      'Worked example: total ${formatMoney(205050, Currency.inr)}, '
      'PUC OVERDUE by 9 days, suggested next expiry 29 Dec 2029, '
      'survived restart.',
    );
  });
}
