import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:garage_jobcard/data/garage_repository.dart';
import 'package:garage_jobcard/data/garage_store.dart';
import 'package:garage_jobcard/domain/dates.dart';
import 'package:garage_jobcard/domain/jobcard.dart';
import 'package:garage_jobcard/domain/puc.dart';
import 'package:garage_jobcard/main.dart';

/// Builds a store with one vehicle and one closed job card, so every screen is
/// reachable. The vehicle's dates are set comfortably in the future and the
/// service is recent, so nothing is "due": the home dashboard is quiet and the
/// registration appears only once there.
Future<GarageStore> seeded() async {
  final store = GarageStore(GarageRepository.unavailable());
  final v = await store.addOrGetVehicle(
    registration: 'KA 01 AB 1234',
    model: 'Activa',
    ownerName: 'Asha',
    phone: '09171234567',
    vehicleClass: VehicleClass.private,
    bsStage: BsStage.bs6,
    firstRegistration: const Day(2022, 1, 10),
    expiry: const Day(2030, 6, 15),
  );
  final draft = await store.openDraftFor(v.id);
  await store.updateDraft(
    draft.copyWith(
      odometerKm: 23450,
      complaints: 'routine',
      workDone: 'general service done',
      items: [
        LineItem(
          description: 'Engine oil',
          kind: LineKind.part,
          amountMinor: 120050,
        ),
        LineItem(
          description: 'Labour',
          kind: LineKind.labour,
          amountMinor: 50000,
        ),
      ],
    ),
  );
  await store.closeCard(draft.id);
  return store;
}

/// Opens every screen in turn, settling each. An overflow at this width throws
/// and fails the test.
Future<void> driveEveryScreen(WidgetTester tester) async {
  await tester.pumpWidget(GarageApp(store: await seeded()));
  await tester.pumpAndSettle();

  // Home.
  expect(find.text('Garage Job Cards'), findsOneWidget);
  expect(find.text('KA 01 AB 1234'), findsOneWidget);

  // Settings, then Export, then back to home.
  await tester.tap(find.byIcon(Icons.settings_outlined));
  await tester.pumpAndSettle();
  expect(find.text('Settings'), findsOneWidget);
  await tester.scrollUntilVisible(
    find.text('Export (CSV and summary)'),
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Export (CSV and summary)'));
  await tester.pumpAndSettle();
  expect(find.text('Export'), findsOneWidget);
  await tester.pageBack();
  await tester.pumpAndSettle();
  await tester.pageBack();
  await tester.pumpAndSettle();

  // Vehicle screen.
  await tester.tap(find.text('KA 01 AB 1234'));
  await tester.pumpAndSettle();
  expect(find.text('Reminders'), findsOneWidget);
  expect(find.text('Service history'), findsOneWidget);

  // Edit vehicle (the edit icon lives in the always-visible app bar).
  await tester.tap(find.byIcon(Icons.edit_outlined));
  await tester.pumpAndSettle();
  expect(find.text('Edit vehicle'), findsOneWidget);
  await tester.pageBack();
  await tester.pumpAndSettle();

  // Reminder sheet (first "Prepare reminder" button = the expiry tile, near
  // the top of the screen before any scrolling).
  await tester.tap(
    find.widgetWithText(OutlinedButton, 'Prepare reminder').first,
  );
  await tester.pumpAndSettle();
  expect(find.textContaining('does not send messages'), findsOneWidget);
  await tester.pageBack();
  await tester.pumpAndSettle();

  // New job-card editor (scroll down to its button, then into the sheet).
  await tester.scrollUntilVisible(
    find.widgetWithText(FilledButton, 'New job card'),
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(FilledButton, 'New job card'));
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(
    find.text('Add part'),
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  expect(find.text('Add part'), findsOneWidget);
  expect(find.text('Add labour'), findsOneWidget);
  await tester.pageBack();
  await tester.pumpAndSettle();

  // Closed job-card detail, reached from the history card's unique work line.
  await tester.scrollUntilVisible(
    find.text('general service done'),
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('general service done'));
  await tester.pumpAndSettle();
  expect(find.text('Job card'), findsWidgets);
  await tester.scrollUntilVisible(
    find.text('Correct this card'),
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();

  expect(tester.takeException(), isNull);
}

void main() {
  setUp(() {
    // A cheap phone held in one hand.
    // (view set per-test below so tear-down restores it.)
  });

  testWidgets('every screen opens at 390x844', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await driveEveryScreen(tester);
  });

  testWidgets('every screen opens at 390x844 and text scale 1.3', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await driveEveryScreen(tester);
  });
}
