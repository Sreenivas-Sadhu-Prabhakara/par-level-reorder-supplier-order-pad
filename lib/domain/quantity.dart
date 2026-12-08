/// Quantities are held as whole **thousandths of a unit** in an `int`:
/// 2.5 kg is `2500`, 12 pcs is `12000`, 0.250 L is `250`.
///
/// A kitchen weighs to the gram and pours to the millilitre, and three
/// decimal places hold both exactly. No `double` is ever used, so a par of
/// 0.3 kg minus 0.1 kg is 0.2 kg, not 0.19999.
library;

const int milliPerUnit = 1000;

/// The largest quantity a field may hold: one million units.
const int maxQtyMilli = 1000000000;

/// `2.5`, `12`, `0.25`: trailing zeros dropped, no grouping.
String formatQty(int milli) {
  final negative = milli < 0;
  final abs = negative ? -milli : milli;
  final whole = abs ~/ milliPerUnit;
  final frac = abs % milliPerUnit;
  var text = '$whole';
  if (frac != 0) {
    text +=
        '.${frac.toString().padLeft(3, '0').replaceFirst(RegExp(r'0+$'), '')}';
  }
  return '${negative ? '-' : ''}$text';
}

/// `2.5 kg`, `12 pcs`.
String formatQtyUnit(int milli, String unit) =>
    unit.trim().isEmpty ? formatQty(milli) : '${formatQty(milli)} $unit';

/// Reads `2.5`, `0.250`, `12`, `1,000` or `.5` into thousandths. More than
/// three decimals, a negative, or anything over [maxQtyMilli] is refused.
int? parseQty(String raw) {
  final s = raw.trim().replaceAll(',', '');
  final m = RegExp(r'^(\d{0,7})(?:\.(\d{1,3}))?$').firstMatch(s);
  if (m == null || s.isEmpty || s == '.') return null;
  final whole = m.group(1)!.isEmpty ? 0 : int.parse(m.group(1)!);
  final frac = int.parse((m.group(2) ?? '0').padRight(3, '0'));
  final milli = whole * milliPerUnit + frac;
  return milli > maxQtyMilli ? null : milli;
}

/// Rounds [qtyMilli] up to the next whole multiple of [packMilli].
///
/// Suppliers sell onions by the 5 kg sack and eggs by the tray of 30: if the
/// shortfall is 7 kg, the order is 10 kg. A [packMilli] of zero or less means
/// "loose" and the quantity is returned unchanged.
int roundUpToPack(int qtyMilli, int packMilli) {
  if (qtyMilli <= 0) return 0;
  if (packMilli <= 0) return qtyMilli;
  return ((qtyMilli + packMilli - 1) ~/ packMilli) * packMilli;
}
