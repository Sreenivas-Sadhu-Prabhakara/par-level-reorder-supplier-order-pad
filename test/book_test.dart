import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:par_order_pad/domain/book.dart';
import 'package:par_order_pad/domain/money.dart';
import 'package:par_order_pad/domain/reorder.dart';

import 'fixtures.dart';

/// Counted book with the dairy order (milk 20 L, paneer 2.25 kg) sent.
(Book, PurchaseOrder) withDairyOrder() {
  final b = countedBook();
  final po = toPurchaseOrder(
    buildPlan(b).groups.first,
    id: 'o1',
    number: b.nextOrderNumber,
    at: night,
  );
  return (b.withOrder(po), po);
}

void main() {
  test('suppliers and items stay sorted by name', () {
    final b = sampleBook();
    expect(b.suppliers.map((s) => s.name), ['Anand Dairy', 'Ravi Vegetables']);
    expect(b.items.first.name, 'Coriander');
    final renamed = b.withItem(onion.copyWith(name: 'Aaloo'));
    expect(renamed.items.first.name, 'Aaloo');
    expect(renamed.items.length, b.items.length);
  });

  test('deleting an item forgets its count', () {
    final b = countedBook().withoutItem(onion.id);
    expect(b.itemById(onion.id), isNull);
    expect(b.counts.containsKey(onion.id), isFalse);
  });

  test('a null count clears it', () {
    final b = countedBook().withCount(onion.id, null, night);
    expect(b.counts.containsKey(onion.id), isFalse);
  });

  test('order numbers run on', () {
    final (b, po) = withDairyOrder();
    expect(po.number, 1);
    expect(b.nextOrderNumber, 2);
  });

  group('receiveOrder', () {
    test('records what arrived and the price charged', () {
      final (b, _) = withDairyOrder();
      final r = b.receiveOrder('o1', const [
        Receipt(itemId: 'i-milk', receivedMilli: 18000, unitPriceMinor: 5800),
        Receipt(itemId: 'i-paneer', receivedMilli: 2250, unitPriceMinor: 42000),
      ], morning);
      final o = r.orderById('o1')!;
      expect(o.status, OrderStatus.received);
      expect(o.closedAt, morning);
      expect(o.lines[0].receivedMilli, 18000);
      expect(o.lines[0].actualCostMinor, 104400); // 18 L × ₹58
      expect(o.lines[1].actualCostMinor, 94500); // 2.25 kg × ₹420
      expect(o.actualTotalMinor, 198900);
      // Last prices move to what was actually paid.
      expect(r.itemById('i-milk')!.lastPriceMinor, 5800);
      expect(r.itemById('i-paneer')!.lastPriceMinor, 42000);
      // Delivered goods land on the counted shelf.
      expect(r.counts['i-milk']!.onHandMilli, 28000);
      expect(r.counts['i-paneer']!.onHandMilli, 3000);
      expect(r.onOrderMilli('i-milk'), 0);
    });

    test('a line with no receipt is taken as delivered, unpriced', () {
      final (b, _) = withDairyOrder();
      final r = b.receiveOrder('o1', const [], morning);
      final o = r.orderById('o1')!;
      expect(o.lines[0].receivedMilli, 20000);
      expect(o.lines[0].unitPriceMinor, isNull);
      expect(o.actualTotalMinor, isNull);
      expect(r.itemById('i-milk')!.lastPriceMinor, 5600);
    });

    test('an uncounted item stays uncounted', () {
      final (b, _) = withDairyOrder();
      final r = b
          .withCount('i-milk', null, night)
          .receiveOrder('o1', const [], morning);
      expect(r.counts.containsKey('i-milk'), isFalse);
    });

    test('a closed order cannot be received or cancelled again', () {
      final (b, _) = withDairyOrder();
      final r = b.receiveOrder('o1', const [], morning);
      expect(identical(r.receiveOrder('o1', const [], morning), r), isTrue);
      expect(identical(r.cancelOrder('o1', morning), r), isTrue);
      expect(identical(r.receiveOrder('nope', const [], morning), r), isTrue);
    });
  });

  group('storage format', () {
    test('round-trips through JSON', () {
      final (b0, _) = withDairyOrder();
      final b = b0.copyWith(currency: Currency.php).receiveOrder('o1', const [
        Receipt(itemId: 'i-milk', receivedMilli: 20000, unitPriceMinor: 99),
      ], morning);
      final back = Book.fromJson(jsonDecode(jsonEncode(b.toJson())));
      expect(jsonEncode(back.toJson()), jsonEncode(b.toJson()));
      expect(back.currency, Currency.php);
      expect(back.itemById('i-milk')!.reorderAtMilli, 12000);
      expect(back.supplierById('s-dairy')!.channel, Channel.sms);
      expect(back.orders.single.lines.first.unitPriceMinor, 99);
      expect(back.counts['i-onion']!.at, night);
    });

    test('anything that is not a book is a FormatException', () {
      expect(() => Book.fromJson('hello'), throwsFormatException);
      expect(() => Book.fromJson({'items': 5}), throwsFormatException);
      expect(
        () => Book.fromJson({
          'items': [
            {'id': 3},
          ],
        }),
        throwsFormatException,
      );
    });

    test('an empty map is an empty book', () {
      final b = Book.fromJson(<String, Object?>{});
      expect(b.items, isEmpty);
      expect(b.currency, Currency.inr);
    });
  });
}
