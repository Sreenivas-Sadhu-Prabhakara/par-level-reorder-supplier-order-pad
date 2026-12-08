/// The order book: suppliers, the items a kitchen stocks with their par
/// levels, tonight's stock count, and every order sent.
///
/// Immutable values with `with…` methods that return a new book, so the store
/// can save the whole thing after every change and a test can check any step.
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'money.dart';

/// How an order reaches a supplier.
enum Channel {
  whatsapp('WhatsApp'),
  sms('SMS');

  const Channel(this.label);
  final String label;

  static Channel fromName(String? name) =>
      Channel.values.firstWhere((c) => c.name == name, orElse: () => whatsapp);
}

class Supplier {
  const Supplier({
    required this.id,
    required this.name,
    this.phone = '',
    this.channel = Channel.whatsapp,
  });

  final String id;
  final String name;

  /// As the user typed it; normalised only when a message is sent.
  final String phone;
  final Channel channel;

  Supplier copyWith({String? name, String? phone, Channel? channel}) =>
      Supplier(
        id: id,
        name: name ?? this.name,
        phone: phone ?? this.phone,
        channel: channel ?? this.channel,
      );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'channel': channel.name,
  };

  static Supplier fromJson(Map<String, Object?> j) => Supplier(
    id: j['id'] as String,
    name: j['name'] as String? ?? '',
    phone: j['phone'] as String? ?? '',
    channel: Channel.fromName(j['channel'] as String?),
  );
}

/// One stocked item and the rule for re-ordering it.
class Item {
  const Item({
    required this.id,
    required this.name,
    required this.unit,
    required this.parMilli,
    this.supplierId = '',
    this.packMilli = 0,
    this.reorderAtMilli,
    this.lastPriceMinor,
  });

  final String id;
  final String name;

  /// `kg`, `L`, `pcs`, `tray`… Free text: the kitchen's own words.
  final String unit;

  /// The stock to be back up to after delivery, in thousandths of [unit].
  final int parMilli;

  /// Empty when no supplier is set yet.
  final String supplierId;

  /// Order in whole multiples of this (a 5 kg sack, a tray of 30). Zero means
  /// loose: order exactly the shortfall.
  final int packMilli;

  /// Optional trigger: only order once stock on hand plus on order has fallen
  /// to this level. `null` means top up whenever below par.
  final int? reorderAtMilli;

  /// Price per one [unit] paid on the last delivery, or entered by hand. Used
  /// only to estimate what tonight's order will cost.
  final int? lastPriceMinor;

  Item copyWith({
    String? name,
    String? unit,
    int? parMilli,
    String? supplierId,
    int? packMilli,
    int? Function()? reorderAtMilli,
    int? Function()? lastPriceMinor,
  }) => Item(
    id: id,
    name: name ?? this.name,
    unit: unit ?? this.unit,
    parMilli: parMilli ?? this.parMilli,
    supplierId: supplierId ?? this.supplierId,
    packMilli: packMilli ?? this.packMilli,
    reorderAtMilli: reorderAtMilli == null
        ? this.reorderAtMilli
        : reorderAtMilli(),
    lastPriceMinor: lastPriceMinor == null
        ? this.lastPriceMinor
        : lastPriceMinor(),
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'unit': unit,
    'par': parMilli,
    'supplierId': supplierId,
    'pack': packMilli,
    'reorderAt': reorderAtMilli,
    'lastPrice': lastPriceMinor,
  };

  static Item fromJson(Map<String, Object?> j) => Item(
    id: j['id'] as String,
    name: j['name'] as String? ?? '',
    unit: j['unit'] as String? ?? '',
    parMilli: (j['par'] as num?)?.toInt() ?? 0,
    supplierId: j['supplierId'] as String? ?? '',
    packMilli: (j['pack'] as num?)?.toInt() ?? 0,
    reorderAtMilli: (j['reorderAt'] as num?)?.toInt(),
    lastPriceMinor: (j['lastPrice'] as num?)?.toInt(),
  );
}

/// How much of an item was on the shelf, and when it was counted.
class StockCount {
  const StockCount(this.onHandMilli, this.at);

  final int onHandMilli;
  final DateTime at;

  Map<String, Object?> toJson() => {
    'onHand': onHandMilli,
    'at': at.toIso8601String(),
  };

  static StockCount fromJson(Map<String, Object?> j) => StockCount(
    (j['onHand'] as num).toInt(),
    DateTime.parse(j['at'] as String),
  );
}

enum OrderStatus { open, received, cancelled }

/// One line of a sent order. Names and units are copied in at send time, so
/// the log still reads correctly after an item is renamed or deleted.
class OrderLine {
  const OrderLine({
    required this.itemId,
    required this.itemName,
    required this.unit,
    required this.qtyMilli,
    this.estPriceMinor,
    this.receivedMilli,
    this.unitPriceMinor,
  });

  final String itemId;
  final String itemName;
  final String unit;

  /// What was asked for.
  final int qtyMilli;

  /// The item's last price when the order went out; for the estimate only.
  final int? estPriceMinor;

  /// What actually arrived. `null` until the order is received.
  final int? receivedMilli;

  /// Price per unit actually charged. This is what builds price history.
  final int? unitPriceMinor;

  /// What this line cost as delivered, if a price was entered.
  int? get actualCostMinor => unitPriceMinor == null
      ? null
      : lineCost(receivedMilli ?? qtyMilli, unitPriceMinor!);

  int? get estCostMinor =>
      estPriceMinor == null ? null : lineCost(qtyMilli, estPriceMinor!);

  OrderLine received(int receivedMilli, int? unitPriceMinor) => OrderLine(
    itemId: itemId,
    itemName: itemName,
    unit: unit,
    qtyMilli: qtyMilli,
    estPriceMinor: estPriceMinor,
    receivedMilli: receivedMilli,
    unitPriceMinor: unitPriceMinor,
  );

  Map<String, Object?> toJson() => {
    'itemId': itemId,
    'itemName': itemName,
    'unit': unit,
    'qty': qtyMilli,
    'estPrice': estPriceMinor,
    'received': receivedMilli,
    'unitPrice': unitPriceMinor,
  };

  static OrderLine fromJson(Map<String, Object?> j) => OrderLine(
    itemId: j['itemId'] as String,
    itemName: j['itemName'] as String? ?? '',
    unit: j['unit'] as String? ?? '',
    qtyMilli: (j['qty'] as num).toInt(),
    estPriceMinor: (j['estPrice'] as num?)?.toInt(),
    receivedMilli: (j['received'] as num?)?.toInt(),
    unitPriceMinor: (j['unitPrice'] as num?)?.toInt(),
  );
}

/// One order sent to one supplier: the record that replaces scrolling back
/// through a WhatsApp chat to find out what was asked for and what it cost.
class PurchaseOrder {
  const PurchaseOrder({
    required this.id,
    required this.number,
    required this.supplierId,
    required this.supplierName,
    required this.sentAt,
    required this.channel,
    required this.lines,
    this.status = OrderStatus.open,
    this.closedAt,
  });

  final String id;

  /// 1, 2, 3… in the order they were sent, quoted in the message.
  final int number;
  final String supplierId;
  final String supplierName;
  final DateTime sentAt;
  final Channel channel;
  final List<OrderLine> lines;
  final OrderStatus status;

  /// When it was received or cancelled.
  final DateTime? closedAt;

  bool get isOpen => status == OrderStatus.open;

  /// Sum of the lines that have a last price; `null` if none do.
  int? get estTotalMinor => _sum(lines.map((l) => l.estCostMinor));

  /// Sum of the lines that were priced on receipt; `null` if none were.
  int? get actualTotalMinor => _sum(lines.map((l) => l.actualCostMinor));

  PurchaseOrder copyWith({
    List<OrderLine>? lines,
    OrderStatus? status,
    DateTime? closedAt,
  }) => PurchaseOrder(
    id: id,
    number: number,
    supplierId: supplierId,
    supplierName: supplierName,
    sentAt: sentAt,
    channel: channel,
    lines: lines ?? this.lines,
    status: status ?? this.status,
    closedAt: closedAt ?? this.closedAt,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'number': number,
    'supplierId': supplierId,
    'supplierName': supplierName,
    'sentAt': sentAt.toIso8601String(),
    'channel': channel.name,
    'status': status.name,
    'closedAt': closedAt?.toIso8601String(),
    'lines': [for (final l in lines) l.toJson()],
  };

  static PurchaseOrder fromJson(Map<String, Object?> j) => PurchaseOrder(
    id: j['id'] as String,
    number: (j['number'] as num?)?.toInt() ?? 0,
    supplierId: j['supplierId'] as String? ?? '',
    supplierName: j['supplierName'] as String? ?? '',
    sentAt: DateTime.parse(j['sentAt'] as String),
    channel: Channel.fromName(j['channel'] as String?),
    status: OrderStatus.values.firstWhere(
      (s) => s.name == j['status'],
      orElse: () => OrderStatus.open,
    ),
    closedAt: j['closedAt'] == null
        ? null
        : DateTime.parse(j['closedAt'] as String),
    lines: [
      for (final l in (j['lines'] as List? ?? const []))
        OrderLine.fromJson((l as Map).cast<String, Object?>()),
    ],
  );
}

/// What arrived for one line of an order.
class Receipt {
  const Receipt({
    required this.itemId,
    required this.receivedMilli,
    this.unitPriceMinor,
  });

  final String itemId;
  final int receivedMilli;
  final int? unitPriceMinor;
}

int? _sum(Iterable<int?> values) {
  int? total;
  for (final v in values) {
    if (v != null) total = (total ?? 0) + v;
  }
  return total;
}

class Book {
  const Book({
    this.shopName = '',
    this.currency = Currency.inr,
    this.suppliers = const [],
    this.items = const [],
    this.counts = const {},
    this.orders = const [],
  });

  static const Book empty = Book();

  final String shopName;
  final Currency currency;
  final List<Supplier> suppliers;
  final List<Item> items;

  /// Latest count per item id.
  final Map<String, StockCount> counts;

  /// Oldest first.
  final List<PurchaseOrder> orders;

  Supplier? supplierById(String id) {
    for (final s in suppliers) {
      if (s.id == id) return s;
    }
    return null;
  }

  Item? itemById(String id) {
    for (final i in items) {
      if (i.id == id) return i;
    }
    return null;
  }

  PurchaseOrder? orderById(String id) {
    for (final o in orders) {
      if (o.id == id) return o;
    }
    return null;
  }

  /// Quantity of [itemId] in orders sent but not yet received or cancelled.
  /// Counting it stops tonight's list from ordering the same onions twice.
  int onOrderMilli(String itemId) {
    var total = 0;
    for (final o in orders) {
      if (!o.isOpen) continue;
      for (final l in o.lines) {
        if (l.itemId == itemId) total += l.qtyMilli;
      }
    }
    return total;
  }

  int get nextOrderNumber =>
      orders.fold(0, (m, o) => o.number > m ? o.number : m) + 1;

  Book copyWith({
    String? shopName,
    Currency? currency,
    List<Supplier>? suppliers,
    List<Item>? items,
    Map<String, StockCount>? counts,
    List<PurchaseOrder>? orders,
  }) => Book(
    shopName: shopName ?? this.shopName,
    currency: currency ?? this.currency,
    suppliers: suppliers ?? this.suppliers,
    items: items ?? this.items,
    counts: counts ?? this.counts,
    orders: orders ?? this.orders,
  );

  /// Adds or replaces a supplier, keeping the list sorted by name.
  Book withSupplier(Supplier s) {
    final next = [
      for (final x in suppliers)
        if (x.id != s.id) x,
      s,
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return copyWith(suppliers: next);
  }

  /// Removes a supplier. Its items stay, with no supplier, so nothing stocked
  /// silently drops off the order list. Past orders keep the supplier's name.
  Book withoutSupplier(String id) => copyWith(
    suppliers: [
      for (final s in suppliers)
        if (s.id != id) s,
    ],
    items: [
      for (final i in items)
        i.supplierId == id ? i.copyWith(supplierId: '') : i,
    ],
  );

  Book withItem(Item item) {
    final next = [
      for (final x in items)
        if (x.id != item.id) x,
      item,
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return copyWith(items: next);
  }

  Book withoutItem(String id) => copyWith(
    items: [
      for (final i in items)
        if (i.id != id) i,
    ],
    counts: {...counts}..remove(id),
  );

  /// Records a count. `null` clears it, so the item shows as not counted.
  Book withCount(String itemId, int? onHandMilli, DateTime at) {
    final next = {...counts};
    if (onHandMilli == null) {
      next.remove(itemId);
    } else {
      next[itemId] = StockCount(onHandMilli, at);
    }
    return copyWith(counts: next);
  }

  Book withoutCounts() => copyWith(counts: const {});

  Book withOrder(PurchaseOrder order) => copyWith(
    orders: [
      for (final o in orders)
        if (o.id != order.id) o,
      order,
    ]..sort((a, b) => a.sentAt.compareTo(b.sentAt)),
  );

  /// Marks an open order received.
  ///
  /// Each receipt fills in what arrived and, if given, the price actually
  /// charged. A priced line becomes the item's last price. What arrived is
  /// added to the item's current count, if it has one, because the goods are
  /// now on the shelf; an item never counted stays uncounted rather than
  /// pretending the delivery is all there is. Lines with no receipt are taken
  /// as delivered in full at no recorded price.
  Book receiveOrder(String orderId, List<Receipt> receipts, DateTime at) {
    final order = orderById(orderId);
    if (order == null || !order.isOpen) return this;
    final byItem = {for (final r in receipts) r.itemId: r};

    var next = this;
    final lines = <OrderLine>[];
    for (final line in order.lines) {
      final r = byItem[line.itemId];
      final got = r?.receivedMilli ?? line.qtyMilli;
      final price = r?.unitPriceMinor;
      lines.add(line.received(got, price));

      final item = next.itemById(line.itemId);
      if (item != null && price != null) {
        next = next.withItem(item.copyWith(lastPriceMinor: () => price));
      }
      final count = next.counts[line.itemId];
      if (count != null && got > 0) {
        next = next.withCount(line.itemId, count.onHandMilli + got, at);
      }
    }
    return next.withOrder(
      order.copyWith(lines: lines, status: OrderStatus.received, closedAt: at),
    );
  }

  /// Cancels an open order: its quantities stop counting as on order.
  Book cancelOrder(String orderId, DateTime at) {
    final order = orderById(orderId);
    if (order == null || !order.isOpen) return this;
    return withOrder(
      order.copyWith(status: OrderStatus.cancelled, closedAt: at),
    );
  }

  static const int formatVersion = 1;

  Map<String, Object?> toJson() => {
    'version': formatVersion,
    'shopName': shopName,
    'currency': currency.code,
    'suppliers': [for (final s in suppliers) s.toJson()],
    'items': [for (final i in items) i.toJson()],
    'counts': {for (final e in counts.entries) e.key: e.value.toJson()},
    'orders': [for (final o in orders) o.toJson()],
  };

  /// Reads a stored book. Throws [FormatException] on anything that is not
  /// a book, so the caller can decide what to do with a damaged file.
  static Book fromJson(Object? json) {
    if (json is! Map) throw const FormatException('not an order book');
    final j = json.cast<String, Object?>();
    try {
      List<Map<String, Object?>> list(String key) => [
        for (final e in (j[key] as List? ?? const []))
          (e as Map).cast<String, Object?>(),
      ];
      final counts = (j['counts'] as Map? ?? const {}).cast<String, Object?>();
      return Book(
        shopName: j['shopName'] as String? ?? '',
        currency: Currency.fromCode(j['currency'] as String?),
        suppliers: list('suppliers').map(Supplier.fromJson).toList(),
        items: list('items').map(Item.fromJson).toList(),
        counts: {
          for (final e in counts.entries)
            e.key: StockCount.fromJson(
              (e.value as Map).cast<String, Object?>(),
            ),
        },
        orders: list('orders').map(PurchaseOrder.fromJson).toList(),
      );
    } on TypeError {
      throw const FormatException('damaged order book');
    }
  }
}
