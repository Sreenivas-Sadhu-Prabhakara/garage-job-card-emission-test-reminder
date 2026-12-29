import 'package:flutter/foundation.dart';

import '../domain/dates.dart';
import '../domain/garage.dart';
import '../domain/jobcard.dart';
import '../domain/puc.dart';
import '../domain/reminder_action.dart';
import 'garage_repository.dart';

/// Holds the one book the app is showing and writes every change straight to
/// the device.
///
/// All the arithmetic lives in the domain layer; this class decides *when* to
/// save, where new ids come from, and it enforces the one rule the UI must
/// never be able to break: a closed job card is never edited or deleted.
class GarageStore extends ChangeNotifier {
  GarageStore(this._repository) {
    final result = _repository.load();
    _garage = result.garage;
    _dataUnreadable = result.corrupt;
  }

  final GarageRepositoryLike _repository;

  late Garage _garage;
  Garage get garage => _garage;

  bool _dataUnreadable = false;

  /// True when there is a stored document that could not be read. While this is
  /// set the store refuses to write, so the unreadable document is not
  /// overwritten; the UI offers "start fresh", which clears it.
  bool get dataUnreadable => _dataUnreadable;

  String? _saveError;
  String? get saveError => _saveError;

  int _sequence = 0;

  String _newId(String prefix) {
    _sequence++;
    final stamp = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    return '$prefix-$stamp-$_sequence';
  }

  Future<void> _commit(Garage next) async {
    if (_dataUnreadable) return; // never write over an unreadable document
    _garage = next;
    notifyListeners();
    final ok = await _repository.save(next);
    final error = ok ? null : 'This device would not store the last change.';
    if (error != _saveError) {
      _saveError = error;
      notifyListeners();
    }
  }

  // --------------------------------------------------------------- settings

  Future<void> setSettings(GarageSettings settings) =>
      _commit(_garage.withSettings(settings));

  Future<void> setPucRules(PucRuleSet rules) =>
      _commit(_garage.withSettings(_garage.settings.copyWith(pucRules: rules)));

  // ---------------------------------------------------------------- vehicles

  /// The existing vehicle whose registration matches [registration], or null.
  /// The UI calls this before creating one so it can show the look-alike.
  Vehicle? existingByRegistration(String registration) =>
      _garage.vehicleByRegistration(registration);

  /// Creates a vehicle, or returns the existing one if the registration already
  /// matches (so the same plate typed differently never opens a second,
  /// empty history — trap #20).
  Future<Vehicle> addOrGetVehicle({
    required String registration,
    String model = '',
    String ownerName = '',
    String phone = '',
    VehicleClass vehicleClass = VehicleClass.private,
    BsStage bsStage = BsStage.unknown,
    Day? firstRegistration,
    Day? expiry,
  }) async {
    final existing = _garage.vehicleByRegistration(registration);
    if (existing != null) return existing;
    final vehicle = Vehicle(
      id: _newId('v'),
      registration: registration.trim(),
      model: model.trim(),
      ownerName: ownerName.trim(),
      phone: phone.trim(),
      vehicleClass: vehicleClass,
      bsStage: bsStage,
      firstRegistration: firstRegistration,
      expiry: expiry,
      createdAtIso: DateTime.now().toIso8601String(),
    );
    await _commit(_garage.withVehicle(vehicle));
    return vehicle;
  }

  /// Updates a vehicle's master data. Refuses to change the registration to one
  /// that already belongs to a different vehicle, which would hide a merge.
  /// Returns an error message, or null on success.
  Future<String?> updateVehicle(Vehicle vehicle) async {
    final clash = _garage.vehicleByRegistration(vehicle.registration);
    if (clash != null && clash.id != vehicle.id) {
      return 'Another vehicle is already saved as ${clash.registration}.';
    }
    await _commit(_garage.withVehicle(vehicle));
    return null;
  }

  Future<void> deleteVehicle(String vehicleId) =>
      _commit(_garage.withoutVehicle(vehicleId));

  // --------------------------------------------------------------- job cards

  /// The open draft for a vehicle, creating one if there is none.
  Future<JobCard> openDraftFor(String vehicleId) async {
    final existing = _garage.openCardFor(vehicleId);
    if (existing != null) return existing;
    final card = JobCard(
      id: _newId('j'),
      vehicleId: vehicleId,
      status: CardStatus.open,
      createdAt: DateTime.now(),
    );
    await _commit(_garage.withCard(card));
    return card;
  }

  /// Saves edits to an **open** draft. Refuses a closed card outright: a closed
  /// card is a fixed record. Returns an error message, or null on success.
  Future<String?> updateDraft(JobCard card) async {
    final current = _garage.cardById(card.id);
    if (current == null) return 'That card is gone.';
    if (!current.isOpen) {
      return 'A closed card cannot be edited. Use "Correct" to supersede it.';
    }
    await _commit(_garage.withCard(card.copyWith(status: CardStatus.open)));
    return null;
  }

  /// Closes an open draft into a fixed record.
  Future<String?> closeCard(String cardId) async {
    final current = _garage.cardById(cardId);
    if (current == null) return 'That card is gone.';
    if (!current.isOpen) return 'That card is already closed.';
    await _commit(
      _garage.withCard(
        current.copyWith(status: CardStatus.closed, closedAt: DateTime.now()),
      ),
    );
    return null;
  }

  /// Discards an **open** draft. Closed cards are never deleted.
  Future<String?> discardDraft(String cardId) async {
    final current = _garage.cardById(cardId);
    if (current == null) return null;
    if (!current.isOpen) return 'A closed card cannot be deleted.';
    await _commit(_garage.withoutCard(cardId));
    return null;
  }

  /// Creates a new open draft that corrects (supersedes) a closed card,
  /// pre-filled from it. The original card stays untouched and visible.
  Future<JobCard?> correctCard(String cardId) async {
    final original = _garage.cardById(cardId);
    if (original == null || !original.isClosed) return null;
    // Only one open draft per vehicle; if one exists, the caller edits that.
    final open = _garage.openCardFor(original.vehicleId);
    if (open != null) return open;
    final draft = JobCard(
      id: _newId('j'),
      vehicleId: original.vehicleId,
      status: CardStatus.open,
      createdAt: DateTime.now(),
      odometerKm: original.odometerKm,
      complaints: original.complaints,
      workDone: original.workDone,
      items: List<LineItem>.from(original.items),
      correctsCardId: original.id,
    );
    await _commit(_garage.withCard(draft));
    return draft;
  }

  // --------------------------------------------------------------- reminders

  /// Records that the user prepared a reminder for this vehicle, kind and due
  /// date. Returns the existing record if there already is one for that key,
  /// so "prepared" is not duplicated. Does not mark it sent.
  Future<ReminderAction> prepareReminder({
    required String vehicleId,
    required ReminderKind kind,
    required Day dueDate,
  }) async {
    final existing = _garage.reminderFor(vehicleId, kind, dueDate);
    if (existing != null) return existing;
    final action = ReminderAction(
      id: _newId('r'),
      vehicleId: vehicleId,
      kind: kind,
      dueDateIso: dueDate.toIso(),
      preparedAt: DateTime.now(),
    );
    await _commit(_garage.withReminder(action));
    return action;
  }

  /// Marks a prepared reminder as sent by the user. The app never sets this on
  /// its own.
  Future<void> markReminderSent(String actionId) async {
    for (final r in _garage.reminders) {
      if (r.id == actionId && !r.isSent) {
        await _commit(_garage.withReminder(r.copyWith(sentAt: DateTime.now())));
        return;
      }
    }
  }

  // ------------------------------------------------------------------- reset

  /// Clears the stored document and starts an empty book. Used by "delete all"
  /// and by "start fresh" after an unreadable document. The caller confirms
  /// first; there is no copy anywhere else.
  Future<void> startFresh() async {
    await _repository.clear();
    _garage = Garage.empty;
    _dataUnreadable = false;
    _saveError = null;
    notifyListeners();
  }
}
