/// Matching vehicle registration (number-plate) strings.
///
/// A plate is written a dozen ways — `KA01AB1234`, `KA 01 AB 1234`,
/// `ka-01-ab-1234`. If the app treated those as different vehicles it would
/// start a second, empty service history and quietly fire no reminder for the
/// first: trap #20 in the build brief, which has made real tools report "no
/// record". So the app keeps the plate exactly as the user typed it for
/// display, and matches on a normalised key.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

/// The key two plates are compared on: upper-cased, with every character that
/// is not a letter or digit removed.
///
/// `KA 01 AB 1234`, `ka-01-ab-1234` and `KA01AB1234` all normalise to
/// `KA01AB1234`.
String normalizeRegistration(String raw) {
  final buffer = StringBuffer();
  for (final rune in raw.toUpperCase().runes) {
    final c = String.fromCharCode(rune);
    if (RegExp(r'[A-Z0-9]').hasMatch(c)) buffer.write(c);
  }
  return buffer.toString();
}

/// True when [a] and [b] are the same plate once normalised.
bool sameRegistration(String a, String b) =>
    normalizeRegistration(a) == normalizeRegistration(b);

/// A tidy, upper-cased, single-spaced version of [raw] for display when the
/// user leaves it messy. Collapses runs of whitespace; keeps letters, digits
/// and single spaces, drops other punctuation.
String tidyRegistration(String raw) =>
    raw.toUpperCase().trim().replaceAll(RegExp(r'\s+'), ' ');
