import 'package:flutter_test/flutter_test.dart';
import 'package:par_order_pad/data/book_repository.dart';
import 'package:par_order_pad/data/book_store.dart';
import 'package:par_order_pad/domain/book.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures.dart';

void main() {
  test('the book survives a restart', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = BookStore(BookRepository(prefs), clock: () => night);
    final s = await store.saveSupplier(veg.copyWith());
    expect(s.id, veg.id);
    final fresh = await store.saveSupplier(
      const Supplier(id: '', name: '  New Fish Co ', phone: ' 0917 123 4567 '),
    );
    expect(fresh.id, startsWith('s-'));
    expect(fresh.name, 'New Fish Co');
    await store.saveItem(onion);
    await store.setCount(onion.id, 7000);
    await store.placeOrder(store.plan.groups.single);

    final reopened = BookStore(BookRepository(prefs));
    expect(reopened.book.suppliers.length, 2);
    expect(reopened.book.orders.single.lines.single.qtyMilli, 15000);
    expect(reopened.book.onOrderMilli(onion.id), 15000);
    expect(reopened.plan.isEmpty, isTrue);
  });

  test('a damaged book opens empty and is set aside, not lost', () async {
    SharedPreferences.setMockInitialValues({
      BookRepository.storageKey: '{"items": 5}',
    });
    final prefs = await SharedPreferences.getInstance();
    final store = BookStore(BookRepository(prefs));
    expect(store.book.items, isEmpty);
    expect(
      prefs.getString('${BookRepository.storageKey}.damaged'),
      '{"items": 5}',
    );
  });

  test('overrides apply to tonight only and clear once sent', () async {
    final store = BookStore(BookRepository.unavailable(), clock: () => night);
    for (final s in [veg, dairy]) {
      await store.saveSupplier(s);
    }
    for (final i in [onion, tomato]) {
      await store.saveItem(i);
    }
    await store.setCount(onion.id, 7000);
    await store.setCount(tomato.id, 8000);
    store.setOverride(tomato.id, 2000);
    expect(store.plan.groups.single.lines.length, 2);
    await store.placeOrder(store.plan.groups.single);
    expect(store.overrides, isEmpty);
    expect(store.book.orders.single.lines.map((l) => l.qtyMilli), [
      15000,
      2000,
    ]);
    expect(store.saveError, isNull);
    expect(store.isPersistent, isFalse);
  });

  test('delete everything empties the phone', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = BookStore(BookRepository(prefs));
    await store.saveItem(onion);
    await store.deleteEverything();
    expect(store.book.items, isEmpty);
    expect(prefs.getString(BookRepository.storageKey), isNull);
  });
}
