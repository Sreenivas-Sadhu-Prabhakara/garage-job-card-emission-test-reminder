/// Money handling for the job card.
///
/// Every amount in this app is a whole number of **minor units** held in an
/// `int` — paise for Indian rupees, centavos for Philippine pesos. Integers are
/// used instead of `double` so that adding up a long parts-and-labour bill can
/// never drift by a fraction of a paise. Rounding never happens in arithmetic:
/// a total is the exact sum of its line items.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

/// How a currency groups the digits to the left of the decimal point.
enum DigitGrouping {
  /// Last three digits, then groups of two: `12,34,567`.
  indian,

  /// Groups of three: `1,234,567`.
  western,
}

/// The two currencies this app supports. One garage, one currency.
enum Currency {
  inr('INR', '\u20b9', DigitGrouping.indian),
  php('PHP', '\u20b1', DigitGrouping.western);

  const Currency(this.code, this.symbol, this.grouping);

  /// ISO 4217 code, e.g. `INR`.
  final String code;

  /// Display symbol, e.g. `\u20b9`.
  final String symbol;

  /// Digit grouping convention used when formatting.
  final DigitGrouping grouping;

  /// Minor units in one major unit. 100 for both supported currencies.
  static const int minorUnitsPerMajor = 100;

  /// Parses a stored currency code, falling back to [Currency.inr].
  static Currency fromCode(String? code) {
    for (final c in Currency.values) {
      if (c.code == code) return c;
    }
    return Currency.inr;
  }
}

/// Currency symbols and words stripped before a number is read from input.
const List<String> _currencyMarkers = <String>[
  '\u20b9',
  '\u20b1',
  'rs.',
  'rs',
  'inr',
  'php',
];

/// Groups [digits] (a string of `0`-`9` only) according to [grouping].
String groupDigits(String digits, DigitGrouping grouping) {
  if (digits.length <= 3) return digits;
  switch (grouping) {
    case DigitGrouping.western:
      return _groupFromRight(digits, 3);
    case DigitGrouping.indian:
      final last3 = digits.substring(digits.length - 3);
      final rest = digits.substring(0, digits.length - 3);
      return '${_groupFromRight(rest, 2)},$last3';
  }
}

String _groupFromRight(String digits, int size) {
  final out = <String>[];
  var end = digits.length;
  while (end > size) {
    out.insert(0, digits.substring(end - size, end));
    end -= size;
  }
  out.insert(0, digits.substring(0, end));
  return out.join(',');
}

/// Formats [minor] minor units for display, e.g. `\u20b91,200` or `\u20b1200.50`.
///
/// The fractional part is shown only when it is non-zero. A negative amount
/// keeps its minus sign.
String formatMoney(int minor, Currency currency, {bool withSymbol = true}) {
  final negative = minor < 0;
  final abs = negative ? -minor : minor;
  final major = abs ~/ Currency.minorUnitsPerMajor;
  final frac = abs % Currency.minorUnitsPerMajor;
  final body = StringBuffer()
    ..write(groupDigits(major.toString(), currency.grouping));
  if (frac != 0) {
    body.write('.');
    body.write(frac.toString().padLeft(2, '0'));
  }
  final symbol = withSymbol ? currency.symbol : '';
  return '${negative ? '-' : ''}$symbol$body';
}

/// Renders [minor] for a text field the user is about to edit: `200` when the
/// amount is whole, `200.50` when it is not.
///
/// No symbol and no grouping, so whatever comes back out of the field reads
/// straight back through [parseMoneyInput] — the round-trip that trap #25 in
/// the build brief warns about.
String minorToInputString(int minor) {
  final negative = minor < 0;
  final abs = negative ? -minor : minor;
  final major = abs ~/ Currency.minorUnitsPerMajor;
  final frac = abs % Currency.minorUnitsPerMajor;
  final body = frac == 0
      ? '$major'
      : '$major.${frac.toString().padLeft(2, '0')}';
  return '${negative ? '-' : ''}$body';
}

/// Renders [minor] as a plain decimal string such as `200.00`, for export
/// files a spreadsheet has to read back as a number.
String minorToDecimalString(int minor) {
  final negative = minor < 0;
  final abs = negative ? -minor : minor;
  final major = abs ~/ Currency.minorUnitsPerMajor;
  final frac = (abs % Currency.minorUnitsPerMajor).toString().padLeft(2, '0');
  return '${negative ? '-' : ''}$major.$frac';
}

/// The largest amount a single line may hold: 1,00,00,00,000 in minor units.
/// Anything bigger is a slipped finger, not a repair bill. The cap also keeps a
/// long digit run from overflowing an `int`.
const int maxAmountMinor = 100000000000;

/// What went wrong while reading a typed amount, so the UI can say what was
/// typed instead of silently turning it into the wrong number.
class MoneyParseError implements Exception {
  const MoneyParseError(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Reads a typed amount and returns it in minor units.
///
/// Accepts a leading currency symbol/word, an optional `/-` suffix, and a
/// well-formed thousands grouping for [grouping] — Indian `1,00,000` or western
/// `100,000`. A **malformed** group (`1,2000`, a decimal comma like `80,50`,
/// an Indian group where western is expected) is rejected with a message that
/// echoes what was typed, rather than stripped into a different number: that
/// silent strip is trap #25 in the build brief and has corrupted three tools.
///
/// At most two decimal places are kept; a longer fraction is rejected rather
/// than rounded, and anything over [maxAmountMinor] is rejected too. Returns
/// the amount in minor units; throws [MoneyParseError] on anything it will not
/// read.
int parseMoneyInput(String raw, {required DigitGrouping grouping}) {
  final typed = raw.trim();
  var s = typed.toLowerCase();
  if (s.isEmpty) throw const MoneyParseError('Enter an amount.');

  for (final marker in _currencyMarkers) {
    if (s.startsWith(marker)) {
      s = s.substring(marker.length).trim();
      break;
    }
  }
  if (s.endsWith('/-')) s = s.substring(0, s.length - 2).trim();
  if (s.endsWith('/')) s = s.substring(0, s.length - 1).trim();
  if (s.isEmpty) throw MoneyParseError('"$typed" is not an amount.');

  final dots = '.'.allMatches(s).length;
  if (dots > 1) {
    throw MoneyParseError('"$typed" has more than one decimal point.');
  }
  final dot = s.indexOf('.');
  final intPart = dot == -1 ? s : s.substring(0, dot);
  final fracPart = dot == -1 ? '' : s.substring(dot + 1);

  if (dot != -1 && !RegExp(r'^\d{1,2}$').hasMatch(fracPart)) {
    throw MoneyParseError(
      '"$typed" has more than two digits after the decimal point.',
    );
  }
  if (intPart.isEmpty) throw MoneyParseError('"$typed" is not an amount.');

  if (intPart.contains(',')) {
    if (!_validGrouping(intPart, grouping)) {
      final shape = grouping == DigitGrouping.indian
          ? 'like 1,00,000'
          : 'like 100,000';
      throw MoneyParseError(
        '"$typed" is not grouped $shape. Type it plainly, e.g. 100000.',
      );
    }
  } else if (!RegExp(r'^\d+$').hasMatch(intPart)) {
    throw MoneyParseError('"$typed" is not a number.');
  }

  final digits = intPart.replaceAll(',', '');
  final major = int.tryParse(digits);
  if (major == null) throw MoneyParseError('"$typed" is too long.');
  if (major > maxAmountMinor ~/ Currency.minorUnitsPerMajor) {
    throw MoneyParseError('"$typed" is larger than this app handles.');
  }
  final frac = fracPart.isEmpty ? 0 : int.parse(fracPart.padRight(2, '0'));
  return major * Currency.minorUnitsPerMajor + frac;
}

/// True when [intPart] (which contains at least one comma) is a correctly
/// grouped integer for [grouping].
bool _validGrouping(String intPart, DigitGrouping grouping) {
  final groups = intPart.split(',');
  if (groups.any((g) => !RegExp(r'^\d+$').hasMatch(g))) return false;
  final last = groups.last;
  if (last.length != 3) return false;
  final first = groups.first;
  switch (grouping) {
    case DigitGrouping.western:
      if (first.isEmpty || first.length > 3) return false;
      for (final g in groups.sublist(1, groups.length - 1)) {
        if (g.length != 3) return false;
      }
      return true;
    case DigitGrouping.indian:
      if (first.isEmpty || first.length > 2) return false;
      for (final g in groups.sublist(1, groups.length - 1)) {
        if (g.length != 2) return false;
      }
      return true;
  }
}
