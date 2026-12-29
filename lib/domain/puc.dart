/// Suggesting the validity of an Indian PUC (Pollution Under Control)
/// certificate.
///
/// This is a **suggestion only.** The build brief's law_check is explicit: use
/// the expiry date printed on the issued certificate, and use the table merely
/// to suggest the next one. Everywhere a reminder is driven, it is driven by
/// the date the user entered, never by anything computed here.
///
/// The figures come from the Central Motor Vehicles (Sixteenth Amendment)
/// Rules, 2026 (G.S.R. 991(E)), which replaced the flat six-month rule of CMVR
/// rule 115(7). They are held in a [PucRuleSet] the user can edit in settings,
/// because a rate or period in this catalogue is never hard-coded (trap #3):
/// if the rule changes, the user corrects the one place it lives.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'dates.dart';

/// Emission norm the vehicle was built to. India moved BS-IV straight to BS-VI,
/// so there is no BS-V bucket. [unknown] produces no suggestion rather than a
/// guess.
enum BsStage {
  bs1('BS-I'),
  bs2('BS-II'),
  bs3('BS-III'),
  bs4('BS-IV'),
  bs6('BS-VI'),
  unknown('Not sure');

  const BsStage(this.label);
  final String label;

  String get code => name;

  static BsStage fromCode(String? code) {
    for (final s in BsStage.values) {
      if (s.name == code) return s;
    }
    return BsStage.unknown;
  }
}

/// Whether the vehicle is a transport (commercial) vehicle or a private one.
/// The PUC periods differ for BS-VI.
enum VehicleClass {
  private('Private'),
  transport('Transport');

  const VehicleClass(this.label);
  final String label;

  String get code => name;

  static VehicleClass fromCode(String? code) =>
      code == 'transport' ? VehicleClass.transport : VehicleClass.private;
}

/// The three age buckets the BS-VI periods use, in months.
class Bs6Periods {
  const Bs6Periods({
    required this.upToYoungMonths,
    required this.youngToMidMonths,
    required this.overMidMonths,
  });

  /// Validity for a vehicle up to [PucRuleSet.youngMaxYears] years old.
  final int upToYoungMonths;

  /// Validity for a vehicle over young and up to [PucRuleSet.midMaxYears].
  final int youngToMidMonths;

  /// Validity for a vehicle over [PucRuleSet.midMaxYears] years old.
  final int overMidMonths;

  Bs6Periods copyWithMonths({int? upToYoung, int? youngToMid, int? overMid}) =>
      Bs6Periods(
        upToYoungMonths: upToYoung ?? upToYoungMonths,
        youngToMidMonths: youngToMid ?? youngToMidMonths,
        overMidMonths: overMid ?? overMidMonths,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'upToYoung': upToYoungMonths,
    'youngToMid': youngToMidMonths,
    'overMid': overMidMonths,
  };

  static Bs6Periods fromJson(Object? raw, Bs6Periods fallback) {
    if (raw is! Map) return fallback;
    int pick(String k, int d) =>
        raw[k] is int && raw[k] as int > 0 ? raw[k] as int : d;
    return Bs6Periods(
      upToYoungMonths: pick('upToYoung', fallback.upToYoungMonths),
      youngToMidMonths: pick('youngToMid', fallback.youngToMidMonths),
      overMidMonths: pick('overMid', fallback.overMidMonths),
    );
  }
}

/// The whole PUC rule set, editable by the user. Every field is annotated in
/// the UI with its source and effective date and shown as unverified until the
/// user confirms it against the current rule.
class PucRuleSet {
  const PucRuleSet({
    required this.bs123Months,
    required this.bs4Months,
    required this.bs6Private,
    required this.bs6Transport,
    required this.youngMaxYears,
    required this.midMaxYears,
    required this.renewalGraceDays,
    required this.confirmedByUser,
  });

  /// BS-I / II / III: 3 months.
  final int bs123Months;

  /// BS-IV: 6 months.
  final int bs4Months;

  final Bs6Periods bs6Private;
  final Bs6Periods bs6Transport;

  /// "Up to [youngMaxYears] years" bucket boundary (inclusive).
  final int youngMaxYears;

  /// "Over young to [midMaxYears] years" bucket boundary (inclusive).
  final int midMaxYears;

  /// A renewal within this many days before the old expiry runs from the old
  /// expiry date, not the issue date.
  final int renewalGraceDays;

  /// True once the user has ticked "I have checked these against the current
  /// rule". Until then every suggestion is stamped unverified.
  final bool confirmedByUser;

  /// The source these defaults were read from, for the UI and the README.
  static const String source =
      'Central Motor Vehicles (Sixteenth Amendment) Rules, 2026 '
      '(G.S.R. 991(E)), amending CMVR rule 115(7)';

  /// Effective date of G.S.R. 991(E): in force on publication, November 2026.
  static const String effective = 'November 2026';

  /// The figures as recorded in the build brief's law_check (checked 22 Dec
  /// 2026). Starts unconfirmed.
  static const PucRuleSet defaults = PucRuleSet(
    bs123Months: 3,
    bs4Months: 6,
    bs6Private: Bs6Periods(
      upToYoungMonths: 36,
      youngToMidMonths: 12,
      overMidMonths: 6,
    ),
    bs6Transport: Bs6Periods(
      upToYoungMonths: 24,
      youngToMidMonths: 12,
      overMidMonths: 6,
    ),
    youngMaxYears: 6,
    midMaxYears: 10,
    renewalGraceDays: 10,
    confirmedByUser: false,
  );

  PucRuleSet copyWith({
    int? bs123Months,
    int? bs4Months,
    Bs6Periods? bs6Private,
    Bs6Periods? bs6Transport,
    int? youngMaxYears,
    int? midMaxYears,
    int? renewalGraceDays,
    bool? confirmedByUser,
  }) => PucRuleSet(
    bs123Months: bs123Months ?? this.bs123Months,
    bs4Months: bs4Months ?? this.bs4Months,
    bs6Private: bs6Private ?? this.bs6Private,
    bs6Transport: bs6Transport ?? this.bs6Transport,
    youngMaxYears: youngMaxYears ?? this.youngMaxYears,
    midMaxYears: midMaxYears ?? this.midMaxYears,
    renewalGraceDays: renewalGraceDays ?? this.renewalGraceDays,
    confirmedByUser: confirmedByUser ?? this.confirmedByUser,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'bs123Months': bs123Months,
    'bs4Months': bs4Months,
    'bs6Private': bs6Private.toJson(),
    'bs6Transport': bs6Transport.toJson(),
    'youngMaxYears': youngMaxYears,
    'midMaxYears': midMaxYears,
    'renewalGraceDays': renewalGraceDays,
    'confirmedByUser': confirmedByUser,
  };

  static PucRuleSet fromJson(Object? raw) {
    if (raw is! Map) return defaults;
    int pick(String k, int d) =>
        raw[k] is int && raw[k] as int > 0 ? raw[k] as int : d;
    return PucRuleSet(
      bs123Months: pick('bs123Months', defaults.bs123Months),
      bs4Months: pick('bs4Months', defaults.bs4Months),
      bs6Private: Bs6Periods.fromJson(raw['bs6Private'], defaults.bs6Private),
      bs6Transport: Bs6Periods.fromJson(
        raw['bs6Transport'],
        defaults.bs6Transport,
      ),
      youngMaxYears: pick('youngMaxYears', defaults.youngMaxYears),
      midMaxYears: pick('midMaxYears', defaults.midMaxYears),
      renewalGraceDays: pick('renewalGraceDays', defaults.renewalGraceDays),
      confirmedByUser: raw['confirmedByUser'] == true,
    );
  }
}

/// The suggested validity, in months, for a certificate issued to a vehicle of
/// this [stage] and [cls] at [ageYears] whole years from first registration.
///
/// Returns `null` for [BsStage.unknown]: the app then suggests nothing and asks
/// the user for the expiry date on the certificate, rather than inventing one.
int? suggestValidityMonths(
  PucRuleSet rules,
  BsStage stage,
  VehicleClass cls,
  int ageYears,
) {
  switch (stage) {
    case BsStage.bs1:
    case BsStage.bs2:
    case BsStage.bs3:
      return rules.bs123Months;
    case BsStage.bs4:
      return rules.bs4Months;
    case BsStage.bs6:
      final p = cls == VehicleClass.transport
          ? rules.bs6Transport
          : rules.bs6Private;
      if (ageYears <= rules.youngMaxYears) return p.upToYoungMonths;
      if (ageYears <= rules.midMaxYears) return p.youngToMidMonths;
      return p.overMidMonths;
    case BsStage.unknown:
      return null;
  }
}

/// The suggested expiry date of a new PUC certificate issued on [issueDay].
///
/// Age is counted from [firstRegistration]. When [currentExpiry] is given and
/// [issueDay] falls within [PucRuleSet.renewalGraceDays] days before it, the
/// new validity runs from the old expiry date (the amendment's ten-day grace),
/// otherwise from the issue date. Returns `null` when the stage gives no
/// suggestion.
Day? suggestNextExpiry(
  PucRuleSet rules, {
  required BsStage stage,
  required VehicleClass cls,
  required Day firstRegistration,
  required Day issueDay,
  Day? currentExpiry,
}) {
  final ageYears = wholeYearsBetween(firstRegistration, issueDay);
  final months = suggestValidityMonths(rules, stage, cls, ageYears);
  if (months == null) return null;

  var start = issueDay;
  if (currentExpiry != null &&
      issueDay <= currentExpiry &&
      issueDay.daysUntil(currentExpiry) <= rules.renewalGraceDays) {
    start = currentExpiry;
  }
  return start.addMonths(months);
}
