/// The job card itself: one visit to the garage for one vehicle.
///
/// A job card is the service record, so the history must stay trustworthy
/// (trap #4 in the build brief). A card is editable only while it is **open**;
/// once **closed** it is a fixed record and is never edited or deleted. A
/// mistake on a closed card is fixed by a *new* card that references and
/// supersedes it, so the correction is visible and the original stays. Every
/// total is the exact sum of the card's line items — never a stored running
/// total that could drift out of step with the lines.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

/// Whether a line is a part sold or labour charged. Both are positive amounts
/// in minor units; the kind only sorts them on the bill.
enum LineKind {
  part('Part'),
  labour('Labour');

  const LineKind(this.label);
  final String label;

  String get code => name;

  static LineKind fromCode(String? code) =>
      code == 'labour' ? LineKind.labour : LineKind.part;
}

/// One priced line on a job card.
class LineItem {
  /// Throws [ArgumentError] when [amountMinor] is not positive: a zero or
  /// negative line is a mistake, not a bill line.
  LineItem({
    required this.description,
    required this.kind,
    required this.amountMinor,
  }) {
    if (amountMinor <= 0) {
      throw ArgumentError.value(
        amountMinor,
        'amountMinor',
        'a line amount must be greater than zero',
      );
    }
  }

  final String description;
  final LineKind kind;

  /// Always positive, in minor units (paise / centavos).
  final int amountMinor;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'description': description,
    'kind': kind.code,
    'amount': amountMinor,
  };

  static LineItem? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final amount = raw['amount'];
    if (amount is! int || amount <= 0) return null;
    final desc = raw['description'];
    return LineItem(
      description: desc is String ? desc : '',
      kind: LineKind.fromCode(raw['kind'] as String?),
      amountMinor: amount,
    );
  }
}

/// Where a job card is in its life.
enum CardStatus {
  /// Draft: being filled in, fully editable.
  open,

  /// Finished: a fixed record, never edited or deleted.
  closed;

  String get code => name;

  static CardStatus fromCode(String? code) =>
      code == 'closed' ? CardStatus.closed : CardStatus.open;
}

/// One visit: the complaints, the work done, the parts and labour, and the
/// odometer reading taken at the time.
class JobCard {
  JobCard({
    required this.id,
    required this.vehicleId,
    required this.status,
    required this.createdAt,
    this.closedAt,
    this.odometerKm,
    this.complaints = '',
    this.workDone = '',
    this.items = const <LineItem>[],
    this.correctsCardId,
  }) {
    if (odometerKm != null && odometerKm! < 0) {
      throw ArgumentError.value(
        odometerKm,
        'odometerKm',
        'must not be negative',
      );
    }
  }

  final String id;
  final String vehicleId;
  final CardStatus status;

  /// When the card was first opened (a timestamp).
  final DateTime createdAt;

  /// When the card was closed (a timestamp), or null while still open.
  final DateTime? closedAt;

  /// Odometer reading in whole kilometres at this visit, or null if not noted.
  final int? odometerKm;

  final String complaints;
  final String workDone;
  final List<LineItem> items;

  /// If this card was created to correct a closed one, the id of that card.
  final String? correctsCardId;

  bool get isOpen => status == CardStatus.open;
  bool get isClosed => status == CardStatus.closed;

  /// Sum of the part lines, in minor units.
  int get partsTotal => items
      .where((i) => i.kind == LineKind.part)
      .fold(0, (s, i) => s + i.amountMinor);

  /// Sum of the labour lines, in minor units.
  int get labourTotal => items
      .where((i) => i.kind == LineKind.labour)
      .fold(0, (s, i) => s + i.amountMinor);

  /// Parts plus labour, in minor units. The exact sum of the lines, computed
  /// every time — there is no stored total to fall out of step.
  int get grandTotal => partsTotal + labourTotal;

  JobCard copyWith({
    CardStatus? status,
    DateTime? closedAt,
    int? odometerKm,
    bool clearOdometer = false,
    String? complaints,
    String? workDone,
    List<LineItem>? items,
  }) => JobCard(
    id: id,
    vehicleId: vehicleId,
    status: status ?? this.status,
    createdAt: createdAt,
    closedAt: closedAt ?? this.closedAt,
    odometerKm: clearOdometer ? null : (odometerKm ?? this.odometerKm),
    complaints: complaints ?? this.complaints,
    workDone: workDone ?? this.workDone,
    items: items ?? this.items,
    correctsCardId: correctsCardId,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'vehicleId': vehicleId,
    'status': status.code,
    'createdAt': createdAt.toIso8601String(),
    if (closedAt != null) 'closedAt': closedAt!.toIso8601String(),
    if (odometerKm != null) 'odometerKm': odometerKm,
    if (complaints.isNotEmpty) 'complaints': complaints,
    if (workDone.isNotEmpty) 'workDone': workDone,
    'items': items.map((i) => i.toJson()).toList(),
    if (correctsCardId != null) 'correctsCardId': correctsCardId,
  };

  static JobCard? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final vehicleId = raw['vehicleId'];
    final createdAt = DateTime.tryParse(
      raw['createdAt'] is String ? raw['createdAt'] as String : '',
    );
    if (id is! String || id.isEmpty) return null;
    if (vehicleId is! String || vehicleId.isEmpty) return null;
    if (createdAt == null) return null;
    final rawItems = raw['items'];
    final items = <LineItem>[];
    if (rawItems is List) {
      for (final it in rawItems) {
        final li = LineItem.fromJson(it);
        if (li != null) items.add(li);
      }
    }
    final odo = raw['odometerKm'];
    return JobCard(
      id: id,
      vehicleId: vehicleId,
      status: CardStatus.fromCode(raw['status'] as String?),
      createdAt: createdAt,
      closedAt: DateTime.tryParse(
        raw['closedAt'] is String ? raw['closedAt'] as String : '',
      ),
      odometerKm: odo is int && odo >= 0 ? odo : null,
      complaints: raw['complaints'] is String
          ? raw['complaints'] as String
          : '',
      workDone: raw['workDone'] is String ? raw['workDone'] as String : '',
      items: items,
      correctsCardId: raw['correctsCardId'] is String
          ? raw['correctsCardId'] as String
          : null,
    );
  }
}
