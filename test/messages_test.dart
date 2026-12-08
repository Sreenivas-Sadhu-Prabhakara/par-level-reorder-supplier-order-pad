import 'package:flutter_test/flutter_test.dart';
import 'package:par_order_pad/domain/book.dart';
import 'package:par_order_pad/domain/messages.dart';
import 'package:par_order_pad/domain/money.dart';

import 'fixtures.dart';

void main() {
  group('normalizePhone', () {
    test('India', () {
      final cases = <String, String?>{
        '98450 12345': '919845012345',
        '098450-12345': '919845012345',
        '919845012345': '919845012345',
        '+91 98450 12345': '919845012345',
        '0091 9845012345': '919845012345',
        '5845012345': null, // Indian mobiles start 6–9
        '044 2222 3333': null, // Chennai landline
        '12345': null,
        '': null,
        'call ravi': null,
      };
      cases.forEach(
        (raw, want) =>
            expect(normalizePhone(raw, Currency.inr), want, reason: raw),
      );
    });

    test('Philippines', () {
      final cases = <String, String?>{
        '0917 123 4567': '639171234567',
        '917-123-4567': '639171234567',
        '639171234567': '639171234567',
        '+63 917 123 4567': '639171234567',
        '(02) 8123 4567': null,
        '9845012345': '639845012345', // a 10-digit 9… is a PH mobile here
      };
      cases.forEach(
        (raw, want) =>
            expect(normalizePhone(raw, Currency.php), want, reason: raw),
      );
    });

    test('a + number from anywhere is accepted as written', () {
      expect(normalizePhone('+971 50 123 4567', Currency.inr), '971501234567');
      expect(normalizePhone('+0123', Currency.inr), isNull);
      expect(normalizePhone('+1234567', Currency.inr), isNull); // too short
    });
  });

  test('order message lists numbered lines and no prices', () {
    final m = orderMessage(
      shopName: 'Udupi Corner',
      supplierName: 'Ravi',
      orderNumber: 12,
      at: night,
      lines: const [
        (name: 'Onion', qtyMilli: 15000, unit: 'kg'),
        (name: 'Coriander', qtyMilli: 8000, unit: 'bunch'),
        (name: 'Milk', qtyMilli: 2500, unit: 'L'),
      ],
    );
    expect(
      m,
      'Order #12 from Udupi Corner\n'
      '8 Dec 2026\n'
      '\n'
      'Hello Ravi,\n'
      'Please send:\n'
      '1. Onion — 15 kg\n'
      '2. Coriander — 8 bunch\n'
      '3. Milk — 2.5 L\n'
      '\n'
      'Please confirm the price and delivery time. Thank you.',
    );
    expect(m.contains('₹'), isFalse);
  });

  test('message for a logged order matches what was sent', () {
    final po = PurchaseOrder(
      id: 'o',
      number: 3,
      supplierId: 's',
      supplierName: 'Anand Dairy',
      sentAt: night,
      channel: Channel.sms,
      lines: const [
        OrderLine(itemId: 'i', itemName: 'Milk', unit: 'L', qtyMilli: 20000),
      ],
    );
    final m = messageForOrder(po, '');
    expect(m.startsWith('Order #3\n'), isTrue);
    expect(m, contains('1. Milk — 20 L'));
  });

  test('links encode the message for WhatsApp and SMS', () {
    const msg = 'Order #1\n1. Dal & rice — 5 kg';
    final wa = whatsappUri('919845012345', msg);
    expect(
      wa.toString(),
      'https://wa.me/919845012345?text=Order%20%231%0A1.%20Dal%20%26%20rice%20%E2%80%94%205%20kg',
    );
    expect(wa.queryParameters['text'], msg);
    final sms = smsUri('919845012345', msg);
    expect(sms.scheme, 'sms');
    expect(sms.path, '+919845012345');
    expect(Uri.decodeComponent(sms.query.substring('body='.length)), msg);
  });

  test('sendUri picks the channel and refuses an unreadable number', () {
    expect(
      sendUri(Channel.whatsapp, '98450 12345', Currency.inr, 'x')!.host,
      'wa.me',
    );
    expect(
      sendUri(Channel.sms, '98450 12345', Currency.inr, 'x')!.scheme,
      'sms',
    );
    expect(sendUri(Channel.whatsapp, '12', Currency.inr, 'x'), isNull);
  });
}
