import 'package:par_order_pad/domain/book.dart';
import 'package:par_order_pad/domain/money.dart';

final DateTime night = DateTime(2026, 12, 8, 22, 0);
final DateTime morning = DateTime(2026, 12, 9, 8, 30);

const Supplier veg = Supplier(
  id: 's-veg',
  name: 'Ravi Vegetables',
  phone: '98450 12345',
);
const Supplier dairy = Supplier(
  id: 's-dairy',
  name: 'Anand Dairy',
  phone: '+91 99000 11122',
  channel: Channel.sms,
);

/// Onions by the 5 kg sack, tomatoes loose, milk by the litre with a
/// reorder trigger, paneer never priced, and coriander with no supplier.
const Item onion = Item(
  id: 'i-onion',
  name: 'Onion',
  unit: 'kg',
  parMilli: 20000,
  supplierId: 's-veg',
  packMilli: 5000,
  lastPriceMinor: 3200,
);
const Item tomato = Item(
  id: 'i-tomato',
  name: 'Tomato',
  unit: 'kg',
  parMilli: 8000,
  supplierId: 's-veg',
  lastPriceMinor: 2850,
);
const Item milk = Item(
  id: 'i-milk',
  name: 'Milk',
  unit: 'L',
  parMilli: 30000,
  supplierId: 's-dairy',
  reorderAtMilli: 12000,
  lastPriceMinor: 5600,
);
const Item paneer = Item(
  id: 'i-paneer',
  name: 'Paneer',
  unit: 'kg',
  parMilli: 3000,
  supplierId: 's-dairy',
);
const Item coriander = Item(
  id: 'i-coriander',
  name: 'Coriander',
  unit: 'bunch',
  parMilli: 10000,
);

Book sampleBook() {
  var b = const Book(shopName: 'Udupi Corner', currency: Currency.inr);
  for (final s in [veg, dairy]) {
    b = b.withSupplier(s);
  }
  for (final i in [onion, tomato, milk, paneer, coriander]) {
    b = b.withItem(i);
  }
  return b;
}

/// Tonight's count: onions 7 kg, tomatoes 8 kg (at par), milk 10 L,
/// paneer 0.75 kg, coriander 2 bunches.
Book countedBook() => sampleBook()
    .withCount(onion.id, 7000, night)
    .withCount(tomato.id, 8000, night)
    .withCount(milk.id, 10000, night)
    .withCount(paneer.id, 750, night)
    .withCount(coriander.id, 2000, night);
