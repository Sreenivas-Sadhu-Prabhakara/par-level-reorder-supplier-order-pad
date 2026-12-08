/// Tonight's purchase list: what to order, from whom, and roughly what it
/// will cost.
///
/// The rule, per item, with every quantity in thousandths of its unit:
///
/// ```
/// position  = on hand (tonight's count) + on order (sent, not yet received)
/// due       = position < par            (no trigger set)
///           | position <= reorder-at    (trigger set)
/// shortfall = par − position
/// order     = shortfall rounded up to a whole pack (if a pack size is set)
/// ```
///
/// An item that has not been counted is never guessed at: it is listed as
/// not counted, so the cook sees what was skipped.
library;

import 'book.dart';
import 'money.dart';
import 'quantity.dart';

/// One line of tonight's list, before it is sent.
class PlanLine {
  const PlanLine({
    required this.item,
    required this.onHandMilli,
    required this.onOrderMilli,
    required this.shortfallMilli,
    required this.orderMilli,
  });

  final Item item;
  final int onHandMilli;
  final int onOrderMilli;
  final int shortfallMilli;

  /// What will be asked for: the shortfall rounded up to the pack, or the
  /// cook's own override.
  final int orderMilli;

  /// Rounding up to a pack, or an override, can leave more than par.
  int get afterDeliveryMilli => onHandMilli + onOrderMilli + orderMilli;

  int? get estCostMinor => item.lastPriceMinor == null
      ? null
      : lineCost(orderMilli, item.lastPriceMinor!);

  PlanLine withOrderMilli(int qty) => PlanLine(
    item: item,
    onHandMilli: onHandMilli,
    onOrderMilli: onOrderMilli,
    shortfallMilli: shortfallMilli,
    orderMilli: qty,
  );
}

/// Everything due from one supplier. [supplier] is `null` for items that
/// have no supplier set: they are shown, but cannot be sent until one is.
class SupplierOrder {
  const SupplierOrder({required this.supplier, required this.lines});

  final Supplier? supplier;
  final List<PlanLine> lines;

  /// Sum of the lines that have a last price.
  int get estTotalMinor =>
      lines.fold(0, (sum, l) => sum + (l.estCostMinor ?? 0));

  /// Lines with no last price, so the estimate is known to be short.
  int get unpricedLines => lines.where((l) => l.estCostMinor == null).length;
}

class OrderPlan {
  const OrderPlan({required this.groups, required this.notCounted});

  /// One group per supplier with something due, suppliers in name order,
  /// the no-supplier group last.
  final List<SupplierOrder> groups;

  /// Items with a par level but no count, by name.
  final List<Item> notCounted;

  bool get isEmpty => groups.isEmpty;

  int get estTotalMinor => groups.fold(0, (s, g) => s + g.estTotalMinor);
}

/// Whether [item] is due and how much to order, ignoring overrides.
/// Returns `null` when nothing is due.
PlanLine? planLineFor(Item item, int onHandMilli, int onOrderMilli) {
  if (item.parMilli <= 0) return null;
  final position = onHandMilli + onOrderMilli;
  final trigger = item.reorderAtMilli;
  final due = trigger == null ? position < item.parMilli : position <= trigger;
  if (!due) return null;
  final shortfall = item.parMilli - position;
  if (shortfall <= 0) return null;
  return PlanLine(
    item: item,
    onHandMilli: onHandMilli,
    onOrderMilli: onOrderMilli,
    shortfallMilli: shortfall,
    orderMilli: roundUpToPack(shortfall, item.packMilli),
  );
}

/// Builds tonight's list from the book.
///
/// [overrides] maps item id to the quantity the cook typed instead of the
/// computed one: `0` drops the line, any other value replaces it. An override
/// for an item that is not due adds it to the list, so "and two trays of eggs
/// while you're at it" is one tap.
OrderPlan buildPlan(Book book, {Map<String, int> overrides = const {}}) {
  final bySupplier = <String, List<PlanLine>>{};
  final notCounted = <Item>[];

  for (final item in book.items) {
    final count = book.counts[item.id];
    final override = overrides[item.id];
    if (count == null && override == null) {
      if (item.parMilli > 0) notCounted.add(item);
      continue;
    }
    final onHand = count?.onHandMilli ?? 0;
    final onOrder = book.onOrderMilli(item.id);
    var line = count == null ? null : planLineFor(item, onHand, onOrder);
    if (override != null) {
      line = override <= 0
          ? null
          : (line ??
                    PlanLine(
                      item: item,
                      onHandMilli: onHand,
                      onOrderMilli: onOrder,
                      shortfallMilli: 0,
                      orderMilli: override,
                    ))
                .withOrderMilli(override);
    }
    if (line == null) continue;
    final key = book.supplierById(item.supplierId) == null
        ? ''
        : item.supplierId;
    bySupplier.putIfAbsent(key, () => []).add(line);
  }

  final groups = <SupplierOrder>[
    for (final s in book.suppliers)
      if (bySupplier[s.id] case final lines?)
        SupplierOrder(supplier: s, lines: lines),
    if (bySupplier[''] case final lines?)
      SupplierOrder(supplier: null, lines: lines),
  ];
  return OrderPlan(groups: groups, notCounted: notCounted);
}

/// Turns one supplier's group into the order record that is logged the
/// moment it is sent.
PurchaseOrder toPurchaseOrder(
  SupplierOrder group, {
  required String id,
  required int number,
  required DateTime at,
}) {
  final supplier = group.supplier;
  if (supplier == null) {
    throw ArgumentError('an order needs a supplier');
  }
  return PurchaseOrder(
    id: id,
    number: number,
    supplierId: supplier.id,
    supplierName: supplier.name,
    sentAt: at,
    channel: supplier.channel,
    lines: [
      for (final l in group.lines)
        OrderLine(
          itemId: l.item.id,
          itemName: l.item.name,
          unit: l.item.unit,
          qtyMilli: l.orderMilli,
          estPriceMinor: l.item.lastPriceMinor,
        ),
    ],
  );
}
