/// Working out what is due, and writing the reminder the user will send.
///
/// Two rules shape everything here:
///
/// * A reminder is driven by the date the user entered (the PUC expiry, the
///   registration-renewal date, or the last service), never by a value the app
///   assumed. A vehicle with no date is reported as **unknown**, never as
///   "all clear" (trap #11).
/// * The app only *writes* the message and builds a `wa.me` / `sms:` link. It
///   never sends anything (trap #1). In the Philippines it never calls the
///   reminder an "MVIS certificate" and never assumes how long a test is valid,
///   as the build brief's law_check requires.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'dates.dart';
import 'garage.dart';
import 'reminder_action.dart';

/// How a due date stands relative to today.
enum DueStatus {
  /// The date has passed.
  overdue,

  /// Within the reminder lead time.
  dueSoon,

  /// Still comfortably in the future.
  ok,

  /// No date to judge against. Loud, not reassuring.
  unknown;

  bool get needsAttention => this == overdue || this == dueSoon;
}

/// One thing that may be due for one vehicle.
class DueItem {
  const DueItem({
    required this.vehicle,
    required this.kind,
    required this.status,
    required this.dueDate,
    required this.daysUntil,
    this.basis = '',
  });

  final Vehicle vehicle;
  final ReminderKind kind;
  final DueStatus status;

  /// The date it is due, or null when [status] is [DueStatus.unknown].
  final Day? dueDate;

  /// Whole days from today to [dueDate] (negative when overdue); null when
  /// unknown.
  final int? daysUntil;

  /// A short note on where the date came from, e.g. the last service date.
  final String basis;
}

/// The status of [dueDate] as of [today], given a [leadDays] lead time.
DueStatus dueStatusFor(Day? dueDate, Day today, int leadDays) {
  if (dueDate == null) return DueStatus.unknown;
  final days = today.daysUntil(dueDate);
  if (days < 0) return DueStatus.overdue;
  if (days <= leadDays) return DueStatus.dueSoon;
  return DueStatus.ok;
}

/// The expiry (PUC / registration) due item for one vehicle as of [now].
DueItem expiryDueItem(Garage garage, Vehicle vehicle, DateTime now) {
  final today = Day.from(now);
  final lead = garage.settings.reminderLeadDays;
  final status = dueStatusFor(vehicle.expiry, today, lead);
  return DueItem(
    vehicle: vehicle,
    kind: ReminderKind.expiry,
    status: status,
    dueDate: vehicle.expiry,
    daysUntil: vehicle.expiry == null ? null : today.daysUntil(vehicle.expiry!),
  );
}

/// The next-service due item for one vehicle as of [now]. The due date is the
/// last service date plus the garage's own service interval, so it is unknown
/// until there has been at least one closed service.
DueItem serviceDueItem(Garage garage, Vehicle vehicle, DateTime now) {
  final today = Day.from(now);
  final lead = garage.settings.reminderLeadDays;
  final lastService = garage.lastServiceDay(vehicle.id);
  final due = lastService?.addMonths(garage.settings.serviceIntervalMonths);
  return DueItem(
    vehicle: vehicle,
    kind: ReminderKind.service,
    status: dueStatusFor(due, today, lead),
    dueDate: due,
    daysUntil: due == null ? null : today.daysUntil(due),
    basis: lastService == null
        ? 'No service recorded yet.'
        : 'Last service ${lastService.display}.',
  );
}

/// Every due item in the garage as of [now], the ones that need attention
/// first (overdue, then due soon), then by soonest date.
List<DueItem> garageDueItems(Garage garage, DateTime now) {
  final items = <DueItem>[];
  for (final v in garage.vehicles) {
    items.add(expiryDueItem(garage, v, now));
    items.add(serviceDueItem(garage, v, now));
  }
  int rank(DueStatus s) => switch (s) {
    DueStatus.overdue => 0,
    DueStatus.dueSoon => 1,
    DueStatus.unknown => 2,
    DueStatus.ok => 3,
  };
  items.sort((a, b) {
    final byStatus = rank(a.status).compareTo(rank(b.status));
    if (byStatus != 0) return byStatus;
    final ad = a.daysUntil, bd = b.daysUntil;
    if (ad == null && bd == null) return 0;
    if (ad == null) return 1;
    if (bd == null) return -1;
    return ad.compareTo(bd);
  });
  return items;
}

/// The due items that need the user's attention now (overdue or due soon).
List<DueItem> attentionItems(Garage garage, DateTime now) =>
    garageDueItems(garage, now).where((i) => i.status.needsAttention).toList();

/// The reminder message for a due item, in plain English, ready for the user
/// to send from their own WhatsApp or SMS. The wording is honest about the
/// Philippine position and never promises the app will send it.
String reminderMessage(Garage garage, DueItem item) {
  final v = item.vehicle;
  final reg = v.registration.trim();
  final owner = v.ownerName.trim();
  final hello = owner.isEmpty ? 'Hello,' : 'Hello $owner,';
  final due = item.dueDate;
  final country = garage.settings.country;

  final body = switch (item.kind) {
    ReminderKind.service =>
      'this is a reminder that your vehicle $reg is due for its next service'
          '${due == null ? '' : ' around ${due.display}'}. '
          'Please book a convenient time with us.',
    ReminderKind.expiry => switch (country) {
      Country.india =>
        'this is a reminder that the PUC (Pollution Under Control) certificate '
            'for your vehicle $reg '
            '${due == null ? 'is due' : 'is due to expire on ${due.display}'}. '
            'Please get it renewed to stay road-legal.',
      Country.philippines =>
        'this is a reminder that the registration of your vehicle $reg '
            '${due == null ? 'is due for renewal' : 'is due for renewal on ${due.display}'}. '
            'You will need an emission test (at a PETC) or a PMVIC inspection '
            'as part of renewal. Please renew before the date.',
    },
  };

  final sign = garage.settings.garageName.trim();
  final signLine = sign.isEmpty ? '' : '\n\u2014 $sign';
  return '$hello $body$signLine';
}

/// A `https://wa.me/...` link that opens WhatsApp on the user's own device with
/// the message pre-filled. If the vehicle has a phone number it opens that
/// chat; otherwise it opens WhatsApp for the user to pick the contact. The app
/// does not open it — it shows it for the user to tap.
String whatsAppLink(Vehicle vehicle, String message) {
  final digits = vehicle.phone.replaceAll(RegExp(r'[^0-9]'), '');
  final text = Uri.encodeComponent(message);
  return digits.isEmpty
      ? 'https://wa.me/?text=$text'
      : 'https://wa.me/$digits?text=$text';
}

/// An `sms:` link that opens the SMS app with the message pre-filled.
String smsLink(Vehicle vehicle, String message) {
  final digits = vehicle.phone.replaceAll(RegExp(r'[^0-9+]'), '');
  final body = Uri.encodeComponent(message);
  return digits.isEmpty ? 'sms:?body=$body' : 'sms:$digits?body=$body';
}
