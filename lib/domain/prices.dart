/// Price history, built only from what suppliers actually charged: the unit
/// prices entered when an order is received. Estimates never count.
library;

import 'book.dart';

class PricePoint {
  const PricePoint({
    required this.at,
    required this.supplierId,
    required this.supplierName,
    required this.orderNumber,
    required this.qtyMilli,
    required this.unitPriceMinor,
  });

  final DateTime at;
  final String supplierId;
  final String supplierName;
  final int orderNumber;
  final int qtyMilli;
  final int unitPriceMinor;
}

/// Every priced delivery of [itemId], oldest first.
List<PricePoint> priceHistory(Book book, String itemId) {
  final out = <PricePoint>[];
  for (final o in book.orders) {
    if (o.status != OrderStatus.received) continue;
    for (final l in o.lines) {
      if (l.itemId != itemId || l.unitPriceMinor == null) continue;
      out.add(
        PricePoint(
          at: o.closedAt ?? o.sentAt,
          supplierId: o.supplierId,
          supplierName: o.supplierName,
          orderNumber: o.number,
          qtyMilli: l.receivedMilli ?? l.qtyMilli,
          unitPriceMinor: l.unitPriceMinor!,
        ),
      );
    }
  }
  out.sort((a, b) => a.at.compareTo(b.at));
  return out;
}

class PriceStats {
  const PriceStats({
    required this.count,
    required this.last,
    required this.previous,
    required this.min,
    required this.max,
    required this.weightedAverage,
    required this.lastBySupplier,
  });

  final int count;
  final int last;
  final int? previous;
  final int min;
  final int max;

  /// Total spent ÷ total quantity, per unit, rounded half up — what a unit
  /// has really cost on average, so a big cheap delivery weighs more than a
  /// small dear one.
  final int weightedAverage;

  /// Latest price per supplier name, for "who is cheaper right now".
  final Map<String, int> lastBySupplier;

  /// Change from the previous delivery in basis points (1% = 100), rounded
  /// toward zero. `null` when there is no earlier price to compare with.
  int? get changeBp => previous == null || previous == 0
      ? null
      : ((last - previous!) * 10000) ~/ previous!;
}

/// `+12.5%`, `-3%`, `0%` from basis points.
String formatChangeBp(int bp) {
  final sign = bp > 0 ? '+' : (bp < 0 ? '-' : '');
  final abs = bp.abs();
  final whole = abs ~/ 100;
  final frac = abs % 100;
  final fracText = frac == 0
      ? ''
      : '.${frac.toString().padLeft(2, '0').replaceFirst(RegExp(r'0$'), '')}';
  return '$sign$whole$fracText%';
}

/// Summary of [history], or `null` if there is none.
PriceStats? priceStats(List<PricePoint> history) {
  if (history.isEmpty) return null;
  var min = history.first.unitPriceMinor;
  var max = min;
  var spent = 0;
  var qty = 0;
  final bySupplier = <String, int>{};
  for (final p in history) {
    if (p.unitPriceMinor < min) min = p.unitPriceMinor;
    if (p.unitPriceMinor > max) max = p.unitPriceMinor;
    // In thousandths of a minor unit, so the division below rounds once.
    spent += p.qtyMilli * p.unitPriceMinor;
    qty += p.qtyMilli;
    bySupplier[p.supplierName] = p.unitPriceMinor;
  }
  final avg = qty == 0
      ? history.last.unitPriceMinor
      : (spent * 2 + qty) ~/ (qty * 2);
  return PriceStats(
    count: history.length,
    last: history.last.unitPriceMinor,
    previous: history.length > 1
        ? history[history.length - 2].unitPriceMinor
        : null,
    min: min,
    max: max,
    weightedAverage: avg,
    lastBySupplier: bySupplier,
  );
}

/// Total actually paid per supplier across received orders in
/// [from, to), for "what did we spend on vegetables this month".
Map<String, int> spendBySupplier(Book book, DateTime from, DateTime to) {
  final out = <String, int>{};
  for (final o in book.orders) {
    if (o.status != OrderStatus.received) continue;
    final at = o.closedAt ?? o.sentAt;
    if (at.isBefore(from) || !at.isBefore(to)) continue;
    final total = o.actualTotalMinor;
    if (total == null) continue;
    out[o.supplierName] = (out[o.supplierName] ?? 0) + total;
  }
  return out;
}
