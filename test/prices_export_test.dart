import 'package:flutter_test/flutter_test.dart';
import 'package:par_order_pad/domain/book.dart';
import 'package:par_order_pad/domain/export.dart';
import 'package:par_order_pad/domain/prices.dart';

import 'fixtures.dart';

PurchaseOrder _milkOrder(String id, int n, DateTime at, String supplier) =>
    PurchaseOrder(
      id: id,
      number: n,
      supplierId: 's-$supplier',
      supplierName: supplier,
      sentAt: at,
      channel: Channel.whatsapp,
      lines: const [
        OrderLine(
          itemId: 'i-milk',
          itemName: 'Milk',
          unit: 'L',
          qtyMilli: 10000,
        ),
      ],
    );

/// Three deliveries of milk: 10 L at ₹56, 30 L at ₹54 from another dairy,
/// then 10 L at ₹60 — and one still open, which must not count.
Book _history() {
  var b = sampleBook();
  final days = [
    DateTime(2026, 12, 1),
    DateTime(2026, 12, 3),
    DateTime(2026, 12, 5),
  ];
  final prices = [5600, 5400, 6000];
  final qty = [10000, 30000, 10000];
  final who = ['Anand', 'Nandini', 'Anand'];
  for (var i = 0; i < 3; i++) {
    b = b.withOrder(_milkOrder('o$i', i + 1, days[i], who[i])).receiveOrder(
      'o$i',
      [
        Receipt(
          itemId: 'i-milk',
          receivedMilli: qty[i],
          unitPriceMinor: prices[i],
        ),
      ],
      days[i].add(const Duration(hours: 10)),
    );
  }
  return b.withOrder(_milkOrder('o3', 4, DateTime(2026, 12, 6), 'Anand'));
}

void main() {
  test('history holds only received, priced lines, oldest first', () {
    final h = priceHistory(_history(), 'i-milk');
    expect(h.map((p) => p.unitPriceMinor), [5600, 5400, 6000]);
    expect(h.map((p) => p.orderNumber), [1, 2, 3]);
    expect(h[1].qtyMilli, 30000);
    expect(priceHistory(_history(), 'i-onion'), isEmpty);
  });

  test('stats: last, change, range and quantity-weighted average', () {
    final s = priceStats(priceHistory(_history(), 'i-milk'))!;
    expect(s.count, 3);
    expect(s.last, 6000);
    expect(s.previous, 5400);
    expect(s.changeBp, 1111); // (60 − 54) / 54 = 11.11%
    expect(s.min, 5400);
    expect(s.max, 6000);
    // (10×56 + 30×54 + 10×60) / 50 = 2780 / 50 = ₹55.60
    expect(s.weightedAverage, 5560);
    expect(s.lastBySupplier, {'Anand': 6000, 'Nandini': 5400});
    expect(priceStats(const []), isNull);
  });

  test('a single price has no change', () {
    final s = priceStats(priceHistory(_history(), 'i-milk').take(1).toList())!;
    expect(s.previous, isNull);
    expect(s.changeBp, isNull);
  });

  test('weighted average rounds half up', () {
    PricePoint p(int qty, int price) => PricePoint(
      at: night,
      supplierId: 's',
      supplierName: 's',
      orderNumber: 1,
      qtyMilli: qty,
      unitPriceMinor: price,
    );
    // (1×100 + 1×101) / 2 = 100.5 → 101
    expect(priceStats([p(1000, 100), p(1000, 101)])!.weightedAverage, 101);
    // (2×100 + 1×101) / 3 = 100.33 → 100
    expect(priceStats([p(2000, 100), p(1000, 101)])!.weightedAverage, 100);
  });

  test('change is formatted as a percentage', () {
    expect(formatChangeBp(1111), '+11.11%');
    expect(formatChangeBp(-350), '-3.5%');
    expect(formatChangeBp(1000), '+10%');
    expect(formatChangeBp(0), '0%');
    expect(formatChangeBp(5), '+0.05%');
  });

  test('spend by supplier counts received orders in the window', () {
    final s = spendBySupplier(
      _history(),
      DateTime(2026, 12, 1),
      DateTime(2026, 12, 5),
    );
    expect(s, {'Anand': 56000, 'Nandini': 162000});
  });

  group('CSV', () {
    test('one row per order line, prices as plain decimals', () {
      final csv = ordersCsv(_history());
      final rows = csv.split('\r\n');
      expect(rows.first, csvHeader.join(','));
      expect(
        rows[2],
        '2,2026-12-03,Nandini,received,2026-12-03,Milk,L,10,30,54.00,1620.00,INR',
      );
      expect(rows[4], '4,2026-12-06,Anand,open,,Milk,L,10,,,,INR');
      expect(rows.length, 6); // header + 4 lines + trailing empty
    });

    test('quotes and defuses awkward fields', () {
      expect(csvField('Dal, toor'), '"Dal, toor"');
      expect(csvField('6" tray'), '"6"" tray"');
      expect(csvField('=HYPERLINK("x")'), '"\'=HYPERLINK(""x"")"');
      expect(csvField('-5'), "'-5");
      expect(csvField('plain'), 'plain');
    });
  });
}
