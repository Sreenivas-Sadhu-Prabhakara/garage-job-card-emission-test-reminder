/// A record that the user *prepared* a reminder, and whether they then marked
/// it sent.
///
/// The app never sends anything (trap #1 in the build brief). It writes the
/// message and hands it over; the user sends it from their own WhatsApp or SMS
/// app and comes back to mark it sent. "Prepared" and "sent" are therefore two
/// different, separately recorded states, and the app never shows as sent what
/// the user did not confirm.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

/// Which reminder this is about.
enum ReminderKind {
  /// Next routine service is due.
  service('Next service'),

  /// The PUC certificate (India) or registration renewal (Philippines) is due.
  expiry('Certificate / registration');

  const ReminderKind(this.label);
  final String label;

  String get code => name;

  static ReminderKind fromCode(String? code) =>
      code == 'service' ? ReminderKind.service : ReminderKind.expiry;
}

/// One prepared reminder, keyed by the vehicle, the kind and the due date it
/// was prepared for.
class ReminderAction {
  ReminderAction({
    required this.id,
    required this.vehicleId,
    required this.kind,
    required this.dueDateIso,
    required this.preparedAt,
    this.sentAt,
  });

  final String id;
  final String vehicleId;
  final ReminderKind kind;

  /// The due date this reminder was prepared for, as `YYYY-MM-DD`. Part of the
  /// key: preparing a reminder for a new due date is a new action, so marking
  /// last year's reminder sent never makes this year's look done.
  final String dueDateIso;

  final DateTime preparedAt;

  /// When the user marked it sent, or null while only prepared.
  final DateTime? sentAt;

  bool get isSent => sentAt != null;

  ReminderAction copyWith({DateTime? sentAt}) => ReminderAction(
    id: id,
    vehicleId: vehicleId,
    kind: kind,
    dueDateIso: dueDateIso,
    preparedAt: preparedAt,
    sentAt: sentAt ?? this.sentAt,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'vehicleId': vehicleId,
    'kind': kind.code,
    'dueDate': dueDateIso,
    'preparedAt': preparedAt.toIso8601String(),
    if (sentAt != null) 'sentAt': sentAt!.toIso8601String(),
  };

  static ReminderAction? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final vehicleId = raw['vehicleId'];
    final dueDate = raw['dueDate'];
    final preparedAt = DateTime.tryParse(
      raw['preparedAt'] is String ? raw['preparedAt'] as String : '',
    );
    if (id is! String || id.isEmpty) return null;
    if (vehicleId is! String || vehicleId.isEmpty) return null;
    if (dueDate is! String || dueDate.isEmpty) return null;
    if (preparedAt == null) return null;
    return ReminderAction(
      id: id,
      vehicleId: vehicleId,
      kind: ReminderKind.fromCode(raw['kind'] as String?),
      dueDateIso: dueDate,
      preparedAt: preparedAt,
      sentAt: DateTime.tryParse(
        raw['sentAt'] is String ? raw['sentAt'] as String : '',
      ),
    );
  }
}
