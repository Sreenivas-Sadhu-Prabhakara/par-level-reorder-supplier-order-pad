import 'package:flutter_test/flutter_test.dart';
import 'package:par_order_pad/domain/book.dart';
import 'package:par_order_pad/domain/reorder.dart';

import 'fixtures.dart';

void main() {
  group('planLineFor', () {
    test('tops up to par when below it', () {
      final l = planLineFor(tomato, 5000, 0)!;
      expect(l.shortfallMilli, 3000);
      expect(l.orderMilli, 3000);
    });

    test('nothing at or above par', () {
      expect(planLineFor(tomato, 8000, 0), isNull);
      expect(planLineFor(tomato, 9000, 0), isNull);
    });

    test('rounds the shortfall up to a whole pack', () {
      final l = planLineFor(onion, 7000, 0)!;
      expect(l.shortfallMilli, 13000);
      expect(l.orderMilli, 15000);
      expect(l.afterDeliveryMilli, 22000);
    });

    test('a reorder trigger waits until stock falls to it', () {
      expect(planLineFor(milk, 13000, 0), isNull); // above 12 L trigger
      final l = planLineFor(milk, 12000, 0)!; // at the trigger
      expect(l.orderMilli, 18000); // back up to the 30 L par
    });

    test('stock already on order counts toward par', () {
      expect(planLineFor(tomato, 5000, 3000), isNull);
      expect(planLineFor(tomato, 5000, 1000)!.orderMilli, 2000);
    });

    test('a zero par is never ordered', () {
      expect(planLineFor(tomato.copyWith(parMilli: 0), 0, 0), isNull);
    });
  });

  group('buildPlan', () {
    test('groups tonight\'s list by supplier, no-supplier last', () {
      final plan = buildPlan(countedBook());
      expect(plan.groups.map((g) => g.supplier?.name), [
        'Anand Dairy',
        'Ravi Vegetables',
        null,
      ]);
      final dairyLines = plan.groups[0].lines;
      expect(dairyLines.map((l) => (l.item.name, l.orderMilli)), [
        ('Milk', 20000),
        ('Paneer', 2250),
      ]);
      // Tomato is at par, so only onions from the vegetable man.
      expect(plan.groups[1].lines.single.item.name, 'Onion');
      expect(plan.groups[2].lines.single.item.name, 'Coriander');
      expect(plan.notCounted, isEmpty);
    });

    test('estimates cost from last prices and flags unpriced lines', () {
      final plan = buildPlan(countedBook());
      final d = plan.groups[0];
      expect(d.estTotalMinor, 112000); // 20 L × ₹56
      expect(d.unpricedLines, 1); // paneer
      expect(plan.groups[1].estTotalMinor, 48000); // 15 kg × ₹32
      expect(plan.estTotalMinor, 160000);
    });

    test('uncounted items are listed, never guessed', () {
      final b = sampleBook().withCount(onion.id, 7000, night);
      final plan = buildPlan(b);
      expect(plan.groups.single.lines.single.item.id, onion.id);
      expect(plan.notCounted.map((i) => i.name), [
        'Coriander',
        'Milk',
        'Paneer',
        'Tomato',
      ]);
    });

    test('overrides change, drop or add a line', () {
      final plan = buildPlan(
        countedBook(),
        overrides: {onion.id: 12000, paneer.id: 0, tomato.id: 2000},
      );
      final vegLines = plan.groups
          .firstWhere((g) => g.supplier?.id == veg.id)
          .lines;
      expect(vegLines.map((l) => (l.item.name, l.orderMilli)), [
        ('Onion', 12000),
        ('Tomato', 2000),
      ]);
      final dairyLines = plan.groups
          .firstWhere((g) => g.supplier?.id == dairy.id)
          .lines;
      expect(dairyLines.map((l) => l.item.name), ['Milk']);
    });

    test('an item whose supplier was deleted falls into no-supplier', () {
      final b = countedBook().withoutSupplier(veg.id);
      final plan = buildPlan(b);
      expect(plan.groups.last.supplier, isNull);
      expect(plan.groups.last.lines.map((l) => l.item.name), [
        'Coriander',
        'Onion',
      ]);
    });

    test('a sent order clears its lines from the next plan', () {
      final b = countedBook();
      final group = buildPlan(b).groups.first;
      final po = toPurchaseOrder(group, id: 'o1', number: 1, at: night);
      final after = buildPlan(b.withOrder(po));
      expect(after.groups.any((g) => g.supplier?.id == dairy.id), isFalse);
      expect(b.withOrder(po).onOrderMilli(milk.id), 20000);
    });

    test('a cancelled order stops counting as on order', () {
      final b = countedBook();
      final po = toPurchaseOrder(
        buildPlan(b).groups.first,
        id: 'o1',
        number: 1,
        at: night,
      );
      final cancelled = b.withOrder(po).cancelOrder('o1', morning);
      expect(cancelled.onOrderMilli(milk.id), 0);
      expect(buildPlan(cancelled).groups.first.supplier?.id, dairy.id);
    });
  });

  test('toPurchaseOrder refuses the no-supplier group', () {
    final plan = buildPlan(countedBook());
    expect(
      () => toPurchaseOrder(plan.groups.last, id: 'x', number: 1, at: night),
      throwsArgumentError,
    );
  });

  test('toPurchaseOrder snapshots names, units and last prices', () {
    final po = toPurchaseOrder(
      buildPlan(countedBook()).groups.first,
      id: 'o1',
      number: 7,
      at: night,
    );
    expect(po.supplierName, 'Anand Dairy');
    expect(po.channel, Channel.sms);
    expect(po.number, 7);
    expect(po.lines.first.unit, 'L');
    expect(po.lines.first.estPriceMinor, 5600);
    expect(po.estTotalMinor, 112000);
    expect(po.isOpen, isTrue);
  });
}
