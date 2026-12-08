import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:par_order_pad/data/book_repository.dart';
import 'package:par_order_pad/data/book_store.dart';
import 'package:par_order_pad/main.dart';

/// Drives the real widget tree over a book held in memory, from an empty
/// phone to a priced delivery.
void main() {
  testWidgets('setup → count → send → receive → price history', (tester) async {
    tester.view.physicalSize = const Size(360, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final opened = <Uri>[];
    final store = BookStore(BookRepository.unavailable());
    await tester.pumpWidget(
      OrderPadApp(
        store: store,
        openUri: (uri) async {
          opened.add(uri);
          return true;
        },
      ),
    );
    await tester.pumpAndSettle();

    Future<void> tap(Finder f) async {
      await tester.ensureVisible(f.first);
      await tester.tap(f.first);
      await tester.pumpAndSettle();
    }

    Future<void> type(String label, String text) async {
      await tester.enterText(find.widgetWithText(TextField, label), text);
      await tester.pumpAndSettle();
    }

    // A new book opens on Setup and warns that nothing will be kept.
    expect(find.textContaining('no storage'), findsOneWidget);
    await type('Kitchen name (shown in orders)', 'Udupi Corner');

    await tap(find.text('Add supplier'));
    await type('Name', 'Ravi Veg');
    await type('Mobile number', '12');
    expect(find.text('Cannot read this as a mobile number'), findsOneWidget);
    await type('Mobile number', '98450 12345');
    await tap(find.text('Save'));
    expect(find.text('Ravi Veg'), findsOneWidget);

    await tap(find.text('Add item'));
    await type('Item', 'Onion');
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ravi Veg').last);
    await tester.pumpAndSettle();
    await type('Par level', '20');
    await type('Order in packs of (optional)', '5');
    await type('Reorder at (optional)', '25');
    expect(find.text('Must be below the par level'), findsOneWidget);
    await type('Reorder at (optional)', '');
    await type('Last price per kg (optional)', '32');
    await tap(find.text('Save'));
    expect(find.textContaining('par 20 kg · pack 5'), findsOneWidget);

    // Count: 7 kg on the shelf.
    await tap(find.text('Count'));
    await tester.enterText(find.byType(TextField).first, '7');
    await tester.pumpAndSettle();
    expect(store.book.counts.values.single.onHandMilli, 7000);

    // Order: 13 kg short, rounded up to three 5 kg sacks.
    await tap(find.text('See order'));
    expect(find.text('15 kg'), findsOneWidget);
    expect(find.text('₹480'), findsOneWidget);
    await tap(find.text('Send WhatsApp'));
    expect(opened.single.host, 'wa.me');
    expect(opened.single.path, '/919845012345');
    expect(opened.single.queryParameters['text'], contains('1. Onion — 15 kg'));
    expect(
      opened.single.queryParameters['text'],
      startsWith('Order #1 from Udupi Corner'),
    );
    expect(find.textContaining('Nothing to order'), findsOneWidget);

    // Log: receive 15 kg at ₹34/kg.
    await tap(find.text('Log'));
    await tap(find.text('#1 Ravi Veg'));
    await type('Price per kg', '34');
    await tap(find.text('Mark received'));
    expect(find.text('Paid ₹510'), findsOneWidget);
    expect(store.book.items.single.lastPriceMinor, 3400);
    expect(store.book.counts.values.single.onHandMilli, 22000);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tap(find.text('Prices'));
    expect(find.text('₹34/kg'), findsOneWidget);
    await tap(find.text('Onion'));
    expect(find.text('Onion prices'), findsOneWidget);
    expect(find.textContaining('Average ₹34/kg'), findsOneWidget);
  });
}
