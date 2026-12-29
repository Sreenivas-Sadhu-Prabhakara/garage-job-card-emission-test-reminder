/// Plain-text exports: a CSV of every job card and a readable summary of what
/// is due. The user's only backup, so it is exact and self-describing.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'dates.dart';
import 'garage.dart';
import 'money.dart';
import 'reminder.dart';

String _csvField(String value) {
  if (value.contains(',') ||
      value.contains('"') ||
      value.contains('\n') ||
      value.contains('\r')) {
    return '"${value.replaceAll('"', '""')}"';
  }
  return value;
}

String _row(List<String> cells) => cells.map(_csvField).join(',');

/// A CSV with one row per job card. Amounts are plain decimals in the garage's
/// currency so a spreadsheet reads them as numbers; the currency is named in
/// its own column and in the header comment.
String exportCardsCsv(Garage garage) {
  final out = StringBuffer();
  out.writeln(
    '# Garage job cards. Amounts are in ${garage.currency.code} '
    '(${garage.currency.symbol}), exact to the minor unit.',
  );
  out.writeln(
    _row(<String>[
      'registration',
      'model',
      'owner',
      'card_id',
      'status',
      'superseded',
      'corrects_card',
      'created',
      'closed',
      'odometer_km',
      'complaints',
      'work_done',
      'parts_total',
      'labour_total',
      'grand_total',
    ]),
  );
  // Newest first, grouped by vehicle for readability.
  for (final v in garage.vehicles) {
    for (final c in garage.cardsFor(v.id)) {
      out.writeln(
        _row(<String>[
          v.registration,
          v.model,
          v.ownerName,
          c.id,
          c.status.code,
          garage.isSuperseded(c.id) ? 'yes' : 'no',
          c.correctsCardId ?? '',
          formatTimestamp(c.createdAt),
          c.closedAt == null ? '' : formatTimestamp(c.closedAt!),
          c.odometerKm?.toString() ?? '',
          c.complaints,
          c.workDone,
          minorToDecimalString(c.partsTotal),
          minorToDecimalString(c.labourTotal),
          minorToDecimalString(c.grandTotal),
        ]),
      );
    }
  }
  return out.toString();
}

String _statusWord(DueStatus s) => switch (s) {
  DueStatus.overdue => 'OVERDUE',
  DueStatus.dueSoon => 'due soon',
  DueStatus.ok => 'ok',
  DueStatus.unknown => 'date not entered',
};

/// A readable summary of every vehicle and what is due as of [now].
String exportVehicleSummary(Garage garage, DateTime now) {
  final out = StringBuffer();
  final name = garage.settings.garageName.trim();
  out.writeln(name.isEmpty ? 'Garage summary' : '$name — summary');
  out.writeln(
    'As of ${Day.from(now).display}. '
    'Country: ${garage.settings.country.label}.',
  );
  out.writeln('');
  if (garage.vehicles.isEmpty) {
    out.writeln('No vehicles recorded yet.');
    return out.toString();
  }
  final expiryLabel = garage.settings.country == Country.india
      ? 'PUC expiry'
      : 'Registration renewal';
  for (final v in garage.vehicles) {
    final expiry = expiryDueItem(garage, v, now);
    final service = serviceDueItem(garage, v, now);
    out.writeln(
      '${v.registration}'
      '${v.model.isEmpty ? '' : ' (${v.model})'}'
      '${v.ownerName.isEmpty ? '' : ' — ${v.ownerName}'}',
    );
    out.writeln(
      '  $expiryLabel: '
      '${v.expiry?.display ?? '—'} [${_statusWord(expiry.status)}]',
    );
    out.writeln(
      '  Next service: '
      '${service.dueDate?.display ?? '—'} [${_statusWord(service.status)}]',
    );
    out.writeln('');
  }
  return out.toString();
}
