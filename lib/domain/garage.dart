/// The whole book: the garage's settings, its vehicles, every job card and
/// every prepared reminder. Immutable — each change returns a new [Garage],
/// which keeps the derived sums pure and makes saving a single assignment.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'dates.dart';
import 'jobcard.dart';
import 'money.dart';
import 'puc.dart';
import 'registration.dart';
import 'reminder_action.dart';

/// Where the garage is. This decides the currency and, more importantly, what
/// the expiry reminder *means*: an Indian PUC certificate, or a Philippine
/// registration renewal (for which the owner chooses a PETC emission test or a
/// PMVIC inspection).
enum Country {
  india('India', Currency.inr),
  philippines('Philippines', Currency.php);

  const Country(this.label, this.currency);
  final String label;
  final Currency currency;

  String get code => name;

  static Country fromCode(String? code) =>
      code == 'philippines' ? Country.philippines : Country.india;
}

/// The garage's own settings. The service interval is the garage's own policy,
/// not a legal rule, and is labelled as such. The PUC rule set is the one place
/// the statutory periods live.
class GarageSettings {
  const GarageSettings({
    this.country = Country.india,
    this.garageName = '',
    this.serviceIntervalMonths = 6,
    this.serviceIntervalKm = 5000,
    this.reminderLeadDays = 15,
    this.pucRules = PucRuleSet.defaults,
  });

  final Country country;
  final String garageName;

  /// How long after a service the next one is suggested — the garage's policy.
  final int serviceIntervalMonths;

  /// How many kilometres after a service the next one is suggested.
  final int serviceIntervalKm;

  /// How many days before a due date a reminder starts showing as "due soon".
  final int reminderLeadDays;

  final PucRuleSet pucRules;

  Currency get currency => country.currency;

  GarageSettings copyWith({
    Country? country,
    String? garageName,
    int? serviceIntervalMonths,
    int? serviceIntervalKm,
    int? reminderLeadDays,
    PucRuleSet? pucRules,
  }) => GarageSettings(
    country: country ?? this.country,
    garageName: garageName ?? this.garageName,
    serviceIntervalMonths: serviceIntervalMonths ?? this.serviceIntervalMonths,
    serviceIntervalKm: serviceIntervalKm ?? this.serviceIntervalKm,
    reminderLeadDays: reminderLeadDays ?? this.reminderLeadDays,
    pucRules: pucRules ?? this.pucRules,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'country': country.code,
    if (garageName.isNotEmpty) 'garageName': garageName,
    'serviceIntervalMonths': serviceIntervalMonths,
    'serviceIntervalKm': serviceIntervalKm,
    'reminderLeadDays': reminderLeadDays,
    'pucRules': pucRules.toJson(),
  };

  static GarageSettings fromJson(Object? raw) {
    if (raw is! Map) return const GarageSettings();
    int pick(String k, int d) =>
        raw[k] is int && raw[k] as int >= 0 ? raw[k] as int : d;
    return GarageSettings(
      country: Country.fromCode(raw['country'] as String?),
      garageName: raw['garageName'] is String
          ? raw['garageName'] as String
          : '',
      serviceIntervalMonths: pick('serviceIntervalMonths', 6),
      serviceIntervalKm: pick('serviceIntervalKm', 5000),
      reminderLeadDays: pick('reminderLeadDays', 15),
      pucRules: PucRuleSet.fromJson(raw['pucRules']),
    );
  }
}

/// A vehicle, keyed for matching on its normalised registration.
class Vehicle {
  const Vehicle({
    required this.id,
    required this.registration,
    this.model = '',
    this.ownerName = '',
    this.phone = '',
    this.vehicleClass = VehicleClass.private,
    this.bsStage = BsStage.unknown,
    this.firstRegistration,
    this.expiry,
    this.createdAtIso,
  });

  final String id;

  /// As the user typed it, for display. Matching uses [registrationKey].
  final String registration;

  final String model;
  final String ownerName;

  /// Optional, and only used so the user can pick the chat/SMS thread
  /// themselves. The app never dials or messages anyone.
  final String phone;

  final VehicleClass vehicleClass;
  final BsStage bsStage;

  /// First registration date, used to age the vehicle for the PUC suggestion.
  final Day? firstRegistration;

  /// India: the PUC certificate expiry printed on the certificate.
  /// Philippines: the vehicle's registration renewal date.
  /// Null when the user has not entered one — such vehicles are shown as
  /// "date not entered", never as "all clear" (trap #11).
  final Day? expiry;

  final String? createdAtIso;

  /// The key this vehicle is matched on: see [normalizeRegistration].
  String get registrationKey => normalizeRegistration(registration);

  Vehicle copyWith({
    String? registration,
    String? model,
    String? ownerName,
    String? phone,
    VehicleClass? vehicleClass,
    BsStage? bsStage,
    Day? firstRegistration,
    bool clearFirstRegistration = false,
    Day? expiry,
    bool clearExpiry = false,
  }) => Vehicle(
    id: id,
    registration: registration ?? this.registration,
    model: model ?? this.model,
    ownerName: ownerName ?? this.ownerName,
    phone: phone ?? this.phone,
    vehicleClass: vehicleClass ?? this.vehicleClass,
    bsStage: bsStage ?? this.bsStage,
    firstRegistration: clearFirstRegistration
        ? null
        : (firstRegistration ?? this.firstRegistration),
    expiry: clearExpiry ? null : (expiry ?? this.expiry),
    createdAtIso: createdAtIso,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'registration': registration,
    if (model.isNotEmpty) 'model': model,
    if (ownerName.isNotEmpty) 'ownerName': ownerName,
    if (phone.isNotEmpty) 'phone': phone,
    'vehicleClass': vehicleClass.code,
    'bsStage': bsStage.code,
    if (firstRegistration != null)
      'firstRegistration': firstRegistration!.toIso(),
    if (expiry != null) 'expiry': expiry!.toIso(),
    if (createdAtIso != null) 'createdAt': createdAtIso,
  };

  static Vehicle? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final registration = raw['registration'];
    if (id is! String || id.isEmpty) return null;
    if (registration is! String || registration.trim().isEmpty) return null;
    return Vehicle(
      id: id,
      registration: registration,
      model: raw['model'] is String ? raw['model'] as String : '',
      ownerName: raw['ownerName'] is String ? raw['ownerName'] as String : '',
      phone: raw['phone'] is String ? raw['phone'] as String : '',
      vehicleClass: VehicleClass.fromCode(raw['vehicleClass'] as String?),
      bsStage: BsStage.fromCode(raw['bsStage'] as String?),
      firstRegistration: Day.tryParse(raw['firstRegistration'] as String?),
      expiry: Day.tryParse(raw['expiry'] as String?),
      createdAtIso: raw['createdAt'] is String
          ? raw['createdAt'] as String
          : null,
    );
  }
}

/// The whole book.
class Garage {
  const Garage({
    this.settings = const GarageSettings(),
    this.vehicles = const <Vehicle>[],
    this.cards = const <JobCard>[],
    this.reminders = const <ReminderAction>[],
  });

  static const Garage empty = Garage();

  final GarageSettings settings;
  final List<Vehicle> vehicles;
  final List<JobCard> cards;
  final List<ReminderAction> reminders;

  Currency get currency => settings.currency;

  // ----------------------------------------------------------------- queries

  Vehicle? vehicleById(String id) {
    for (final v in vehicles) {
      if (v.id == id) return v;
    }
    return null;
  }

  /// The vehicle whose registration matches [raw] once normalised, or null.
  /// This is what keeps "KA01AB1234" and "KA 01 AB 1234" one vehicle (trap #20).
  Vehicle? vehicleByRegistration(String raw) {
    final key = normalizeRegistration(raw);
    if (key.isEmpty) return null;
    for (final v in vehicles) {
      if (v.registrationKey == key) return v;
    }
    return null;
  }

  JobCard? cardById(String id) {
    for (final c in cards) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// The ids of closed cards that a later card corrects — so history can mark
  /// them "superseded" without storing a mutable flag on the original.
  Set<String> get supersededCardIds => <String>{
    for (final c in cards)
      if (c.correctsCardId != null) c.correctsCardId!,
  };

  bool isSuperseded(String cardId) => supersededCardIds.contains(cardId);

  /// All cards for a vehicle, newest first (by close time, then create time).
  List<JobCard> cardsFor(String vehicleId) {
    final mine = cards.where((c) => c.vehicleId == vehicleId).toList();
    mine.sort((a, b) {
      final at = (a.closedAt ?? a.createdAt);
      final bt = (b.closedAt ?? b.createdAt);
      return bt.compareTo(at);
    });
    return mine;
  }

  /// The open (draft) card for a vehicle, if any. There is at most one.
  JobCard? openCardFor(String vehicleId) {
    for (final c in cards) {
      if (c.vehicleId == vehicleId && c.isOpen) return c;
    }
    return null;
  }

  /// The latest closed, not-superseded card for a vehicle — "the last service".
  JobCard? latestServiceFor(String vehicleId) {
    JobCard? best;
    for (final c in cardsFor(vehicleId)) {
      if (!c.isClosed || isSuperseded(c.id)) continue;
      best ??= c;
    }
    return best;
  }

  /// The date of the last service (a closed card's close day), or null.
  Day? lastServiceDay(String vehicleId) {
    final card = latestServiceFor(vehicleId);
    final at = card?.closedAt ?? card?.createdAt;
    return at == null ? null : Day.from(at);
  }

  /// The most recent odometer reading recorded for a vehicle, or null.
  int? lastOdometer(String vehicleId) =>
      latestServiceFor(vehicleId)?.odometerKm;

  /// The prepared reminder for this vehicle, kind and due date, if any.
  ReminderAction? reminderFor(
    String vehicleId,
    ReminderKind kind,
    Day dueDate,
  ) {
    final iso = dueDate.toIso();
    for (final r in reminders) {
      if (r.vehicleId == vehicleId && r.kind == kind && r.dueDateIso == iso) {
        return r;
      }
    }
    return null;
  }

  int totalVehicles() => vehicles.length;

  // ---------------------------------------------------------------- mutation

  Garage withSettings(GarageSettings next) => copyWith(settings: next);

  Garage withVehicle(Vehicle vehicle) {
    final next = vehicles.where((v) => v.id != vehicle.id).toList()
      ..add(vehicle);
    return copyWith(vehicles: next);
  }

  Garage withoutVehicle(String vehicleId) => copyWith(
    vehicles: vehicles.where((v) => v.id != vehicleId).toList(),
    cards: cards.where((c) => c.vehicleId != vehicleId).toList(),
    reminders: reminders.where((r) => r.vehicleId != vehicleId).toList(),
  );

  Garage withCard(JobCard card) {
    final next = cards.where((c) => c.id != card.id).toList()..add(card);
    return copyWith(cards: next);
  }

  /// Removes a card. Only ever used for an open draft the user discards: the
  /// store refuses to delete a closed one.
  Garage withoutCard(String cardId) =>
      copyWith(cards: cards.where((c) => c.id != cardId).toList());

  Garage withReminder(ReminderAction action) {
    final next = reminders.where((r) => r.id != action.id).toList()
      ..add(action);
    return copyWith(reminders: next);
  }

  Garage copyWith({
    GarageSettings? settings,
    List<Vehicle>? vehicles,
    List<JobCard>? cards,
    List<ReminderAction>? reminders,
  }) => Garage(
    settings: settings ?? this.settings,
    vehicles: vehicles ?? this.vehicles,
    cards: cards ?? this.cards,
    reminders: reminders ?? this.reminders,
  );

  // ----------------------------------------------------------------- storage

  Map<String, dynamic> toJson() => <String, dynamic>{
    'version': 1,
    'settings': settings.toJson(),
    'vehicles': vehicles.map((v) => v.toJson()).toList(),
    'cards': cards.map((c) => c.toJson()).toList(),
    'reminders': reminders.map((r) => r.toJson()).toList(),
  };

  /// Reads a book back. Unusable vehicle, card or reminder records are skipped,
  /// and cards or reminders pointing at a vehicle that is gone are dropped, so a
  /// half-written file still opens. A document that is present but not JSON at
  /// all is a different matter and is handled by the repository, which refuses
  /// it loudly rather than showing an empty book (trap #23).
  static Garage fromJson(Object? raw) {
    if (raw is! Map) return Garage.empty;
    final vehicles = <Vehicle>[];
    final rawVehicles = raw['vehicles'];
    if (rawVehicles is List) {
      for (final item in rawVehicles) {
        final v = Vehicle.fromJson(item);
        if (v != null && vehicles.every((x) => x.id != v.id)) vehicles.add(v);
      }
    }
    final ids = vehicles.map((v) => v.id).toSet();
    final cards = <JobCard>[];
    final rawCards = raw['cards'];
    if (rawCards is List) {
      for (final item in rawCards) {
        final c = JobCard.fromJson(item);
        if (c != null && ids.contains(c.vehicleId)) cards.add(c);
      }
    }
    final reminders = <ReminderAction>[];
    final rawReminders = raw['reminders'];
    if (rawReminders is List) {
      for (final item in rawReminders) {
        final r = ReminderAction.fromJson(item);
        if (r != null && ids.contains(r.vehicleId)) reminders.add(r);
      }
    }
    return Garage(
      settings: GarageSettings.fromJson(raw['settings']),
      vehicles: vehicles,
      cards: cards,
      reminders: reminders,
    );
  }
}
