/// Money for the order pad.
///
/// Every amount is a whole number of **minor units** in an `int` — paise for
/// rupees, centavos for pesos — so a month of price history can be added up
/// without drifting by a fraction of a paise.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

enum DigitGrouping { indian, western }

/// The two currencies the app supports. Both have 100 minor units to one.
enum Currency {
  inr('INR', '₹', DigitGrouping.indian, '91'),
  php('PHP', '₱', DigitGrouping.western, '63');

  const Currency(this.code, this.symbol, this.grouping, this.dialCode);

  final String code;
  final String symbol;
  final DigitGrouping grouping;

  /// Country calling code of the market this currency implies, used to turn a
  /// local mobile number into the international form WhatsApp needs.
  final String dialCode;

  static const int minorPerMajor = 100;

  static Currency fromCode(String? code) {
    for (final c in Currency.values) {
      if (c.code == code) return c;
    }
    return Currency.inr;
  }
}

/// The largest price or total a single line may hold (1,00,00,000 major
/// units). Anything bigger is a slipped finger, and the cap keeps
/// quantity × price well inside a 64-bit `int`.
const int maxMoneyMinor = 1000000000;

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

/// `₹1,200`, `₱45.50`. The fraction is shown only when it is not zero.
String formatMoney(int minor, Currency currency, {bool withSymbol = true}) {
  final negative = minor < 0;
  final abs = negative ? -minor : minor;
  final major = abs ~/ Currency.minorPerMajor;
  final frac = abs % Currency.minorPerMajor;
  final body = StringBuffer(groupDigits('$major', currency.grouping));
  if (frac != 0) body.write('.${frac.toString().padLeft(2, '0')}');
  return '${negative ? '-' : ''}${withSymbol ? currency.symbol : ''}$body';
}

/// `200` or `200.50`: what goes back into an editable field.
String minorToInput(int minor) {
  final major = minor ~/ Currency.minorPerMajor;
  final frac = minor % Currency.minorPerMajor;
  return frac == 0 ? '$major' : '$major.${frac.toString().padLeft(2, '0')}';
}

/// `200.00`: what a spreadsheet reads back as a number.
String minorToDecimal(int minor) {
  final negative = minor < 0;
  final abs = negative ? -minor : minor;
  final frac = (abs % Currency.minorPerMajor).toString().padLeft(2, '0');
  return '${negative ? '-' : ''}${abs ~/ Currency.minorPerMajor}.$frac';
}

/// Reads a typed price such as `45`, `45.5`, `₹1,200` or `₱32.75` into minor
/// units. More than two decimals, a negative, or anything over
/// [maxMoneyMinor] is refused rather than rounded.
int? parseMoney(String raw) {
  var s = raw.trim().replaceAll(',', '').replaceAll(' ', '');
  for (final prefix in const ['₹', '₱', 'Rs.', 'Rs', 'rs', 'P']) {
    if (s.startsWith(prefix)) {
      s = s.substring(prefix.length);
      break;
    }
  }
  final m = RegExp(r'^(\d{1,9})(?:\.(\d{1,2}))?$').firstMatch(s);
  if (m == null) return null;
  final major = int.parse(m.group(1)!);
  final frac = int.parse((m.group(2) ?? '0').padRight(2, '0'));
  final minor = major * Currency.minorPerMajor + frac;
  return minor > maxMoneyMinor ? null : minor;
}

/// What [qtyMilli] thousandths of a unit cost at [unitPriceMinor] per whole
/// unit, rounded half up to the nearest minor unit.
///
/// 2.5 kg at ₹33.30/kg = 2500 × 3330 / 1000 = 8325 paise = ₹83.25.
int lineCost(int qtyMilli, int unitPriceMinor) {
  assert(qtyMilli >= 0 && unitPriceMinor >= 0);
  return (qtyMilli * unitPriceMinor + 500) ~/ 1000;
}
