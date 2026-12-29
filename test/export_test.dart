import 'package:flutter_test/flutter_test.dart';
import 'package:garage_jobcard/domain/export.dart';
import 'package:garage_jobcard/domain/garage.dart';
import 'package:garage_jobcard/domain/jobcard.dart';

void main() {
  final vehicle = const Vehicle(
    id: 'v1',
    registration: 'KA 01 AB 1234',
    model: 'Activa',
  );
  final card = JobCard(
    id: 'j1',
    vehicleId: 'v1',
    status: CardStatus.closed,
    createdAt: DateTime(2026, 12, 1, 9, 0),
    closedAt: DateTime(2026, 12, 1, 11, 0),
    odometerKm: 23450,
    complaints: 'noise, vibration', // has a comma -> must be quoted
    workDone: 'service',
    items: [
      LineItem(description: 'Oil', kind: LineKind.part, amountMinor: 120050),
      LineItem(
        description: 'Labour',
        kind: LineKind.labour,
        amountMinor: 50000,
      ),
    ],
  );

  test('CSV names the currency, quotes commas, and shows exact decimals', () {
    final g = Garage(vehicles: [vehicle], cards: [card]);
    final csv = exportCardsCsv(g);
    expect(csv, contains('INR'));
    expect(csv, contains('"noise, vibration"')); // comma field quoted
    expect(csv, contains('1200.50')); // parts total, exact
    expect(csv, contains('1700.50')); // grand total, exact
    expect(csv, contains('23450'));
  });

  test(
    'summary flags a missing date as "date not entered", never blank-ok',
    () {
      final g = Garage(vehicles: [vehicle]); // no expiry entered
      final summary = exportVehicleSummary(g, DateTime(2026, 12, 29));
      expect(summary, contains('KA 01 AB 1234'));
      expect(summary, contains('PUC expiry'));
      expect(summary, contains('date not entered'));
    },
  );

  test('Philippine summary labels the expiry as registration renewal', () {
    const settings = GarageSettings(country: Country.philippines);
    final g = Garage(settings: settings, vehicles: [vehicle]);
    final summary = exportVehicleSummary(g, DateTime(2026, 12, 29));
    expect(summary, contains('Registration renewal'));
    expect(summary.toLowerCase(), isNot(contains('mvis')));
  });
}
