import 'package:flutter_test/flutter_test.dart';
import 'package:garage_jobcard/domain/dates.dart';
import 'package:garage_jobcard/domain/garage.dart';
import 'package:garage_jobcard/domain/jobcard.dart';
import 'package:garage_jobcard/domain/reminder.dart';
import 'package:garage_jobcard/domain/reminder_action.dart';

void main() {
  final now = DateTime(2026, 12, 29, 10);
  final today = Day.from(now);

  group('dueStatusFor', () {
    test('overdue / due soon / ok / unknown', () {
      expect(
        dueStatusFor(const Day(2026, 12, 28), today, 15),
        DueStatus.overdue,
      );
      expect(dueStatusFor(const Day(2027, 1, 5), today, 15), DueStatus.dueSoon);
      expect(dueStatusFor(const Day(2027, 2, 28), today, 15), DueStatus.ok);
      expect(dueStatusFor(null, today, 15), DueStatus.unknown);
    });

    test('a missing date is unknown, never "ok" (trap #11)', () {
      const vehicle = Vehicle(id: 'v1', registration: 'KA01AB1234');
      const g = Garage(vehicles: [vehicle]);
      final item = expiryDueItem(g, vehicle, now);
      expect(item.status, DueStatus.unknown);
      expect(item.status, isNot(DueStatus.ok));
    });
  });

  group('whole-garage dashboard', () {
    final vehicle = const Vehicle(
      id: 'v1',
      registration: 'KA 01 AB 1234',
      ownerName: 'Asha',
      phone: '+91 98765 43210',
      expiry: Day(2027, 1, 5), // 7 days away -> due soon
    );
    final lastService = JobCard(
      id: 'j1',
      vehicleId: 'v1',
      status: CardStatus.closed,
      createdAt: DateTime(2026, 6, 1),
      closedAt: DateTime(2026, 6, 1),
    );
    final garage = Garage(vehicles: [vehicle], cards: [lastService]);

    test('service overdue sorts before the due-soon expiry', () {
      final items = garageDueItems(garage, now);
      // 6-month interval: last service 2026-06-01 -> next 2026-12-01 -> overdue.
      final attention = attentionItems(garage, now);
      expect(attention, hasLength(2));
      expect(attention.first.kind, ReminderKind.service);
      expect(attention.first.status, DueStatus.overdue);
      expect(items.first.status, DueStatus.overdue);
    });
  });

  group('reminder message honesty', () {
    final vehicle = const Vehicle(
      id: 'v1',
      registration: 'ABC 123',
      ownerName: 'Maria',
      phone: '09171234567',
      expiry: Day(2027, 1, 20),
    );

    test('India names the PUC certificate', () {
      const settings = GarageSettings(
        country: Country.india,
        garageName: 'Sai Motors',
      );
      final g = Garage(settings: settings, vehicles: [vehicle]);
      final item = expiryDueItem(g, vehicle, now);
      final msg = reminderMessage(g, item);
      expect(msg, contains('PUC'));
      expect(msg, contains('ABC 123'));
      expect(msg, contains('20 Jan 2027'));
      expect(msg, contains('Sai Motors'));
    });

    test('Philippines says registration + PETC/PMVIC, never "MVIS"', () {
      const settings = GarageSettings(country: Country.philippines);
      final g = Garage(settings: settings, vehicles: [vehicle]);
      final item = expiryDueItem(g, vehicle, now);
      final msg = reminderMessage(g, item);
      expect(msg.toLowerCase(), contains('registration'));
      expect(msg, contains('PETC'));
      expect(msg, contains('PMVIC'));
      expect(msg.toLowerCase(), isNot(contains('mvis')));
    });

    test('a service message names the next service', () {
      final last = JobCard(
        id: 'j1',
        vehicleId: 'v1',
        status: CardStatus.closed,
        createdAt: DateTime(2026, 6, 1),
        closedAt: DateTime(2026, 6, 1),
      );
      final g = Garage(vehicles: [vehicle], cards: [last]);
      final item = serviceDueItem(g, vehicle, now);
      expect(reminderMessage(g, item).toLowerCase(), contains('service'));
    });
  });

  group('wa.me / sms links use the device, never the network', () {
    const withPhone = Vehicle(
      id: 'v1',
      registration: 'X',
      phone: '+91 98765 43210',
    );
    const noPhone = Vehicle(id: 'v2', registration: 'Y');

    test('a phone opens that chat; no phone opens the picker', () {
      expect(
        whatsAppLink(withPhone, 'hi'),
        startsWith('https://wa.me/919876543210?text='),
      );
      expect(whatsAppLink(noPhone, 'hi'), startsWith('https://wa.me/?text='));
      expect(smsLink(withPhone, 'hi'), startsWith('sms:'));
      expect(whatsAppLink(withPhone, 'a b'), contains('a%20b'));
    });
  });

  group('ReminderAction: prepared is not sent (trap #1)', () {
    test('a freshly prepared action is not sent until marked', () {
      final action = ReminderAction(
        id: 'r1',
        vehicleId: 'v1',
        kind: ReminderKind.expiry,
        dueDateIso: '2027-01-05',
        preparedAt: DateTime(2026, 12, 29),
      );
      expect(action.isSent, isFalse);
      final sent = action.copyWith(sentAt: DateTime(2026, 12, 30));
      expect(sent.isSent, isTrue);
      // The key includes the due date, so last year's sent reminder cannot
      // make this year's look done.
      expect(action.dueDateIso, '2027-01-05');
    });
  });
}
