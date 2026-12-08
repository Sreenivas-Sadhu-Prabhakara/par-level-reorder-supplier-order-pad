/// The order message a supplier receives, and the links that hand it to
/// WhatsApp or the SMS app. The app never sends anything itself: it opens the
/// user's own app with the text filled in, and the user presses send.
library;

import 'book.dart';
import 'dates.dart';
import 'money.dart';
import 'quantity.dart';

/// Plain text, numbered lines, no prices: the supplier quotes the price, and
/// the kitchen records what was charged when the goods arrive.
String orderMessage({
  required String shopName,
  required String supplierName,
  required int orderNumber,
  required DateTime at,
  required List<({String name, int qtyMilli, String unit})> lines,
}) {
  final b = StringBuffer();
  final from = shopName.trim().isEmpty ? '' : ' from ${shopName.trim()}';
  b.writeln('Order #$orderNumber$from');
  b.writeln(formatDate(at));
  b.writeln();
  if (supplierName.trim().isNotEmpty) {
    b.writeln('Hello ${supplierName.trim()},');
  }
  b.writeln('Please send:');
  var n = 0;
  for (final l in lines) {
    n++;
    b.writeln('$n. ${l.name} — ${formatQtyUnit(l.qtyMilli, l.unit)}');
  }
  b.writeln();
  b.write('Please confirm the price and delivery time. Thank you.');
  return b.toString();
}

/// The message for an order already in the log, for re-sending.
String messageForOrder(PurchaseOrder o, String shopName) => orderMessage(
  shopName: shopName,
  supplierName: o.supplierName,
  orderNumber: o.number,
  at: o.sentAt,
  lines: [
    for (final l in o.lines)
      (name: l.itemName, qtyMilli: l.qtyMilli, unit: l.unit),
  ],
);

/// Turns a phone number as people write it into the international digits
/// WhatsApp's click-to-chat link needs (no `+`, no spaces), or `null` if it
/// cannot be read with confidence.
///
/// - `+` or `00` followed by 8–15 digits: taken as already international.
/// - India (`₹`): a 10-digit mobile starting 6–9, optionally with a leading
///   `0` or `91`, becomes `91XXXXXXXXXX`.
/// - Philippines (`₱`): `09XXXXXXXXX`, `9XXXXXXXXX` or `639XXXXXXXXX`
///   becomes `639XXXXXXXXX`.
///
/// Anything else — a landline, a short code, a number from a third country
/// without its `+` — is refused, and the screen asks for the `+` form.
String? normalizePhone(String raw, Currency market) {
  final cleaned = raw.trim().replaceAll(RegExp(r'[\s\-().]'), '');
  if (cleaned.isEmpty) return null;
  String? international;
  if (cleaned.startsWith('+')) {
    international = cleaned.substring(1);
  } else if (cleaned.startsWith('00')) {
    international = cleaned.substring(2);
  }
  if (international != null) {
    return RegExp(r'^[1-9]\d{7,14}$').hasMatch(international)
        ? international
        : null;
  }
  if (!RegExp(r'^\d+$').hasMatch(cleaned)) return null;

  switch (market) {
    case Currency.inr:
      final m = RegExp(r'^(?:0|91)?([6-9]\d{9})$').firstMatch(cleaned);
      return m == null ? null : '91${m.group(1)}';
    case Currency.php:
      final m = RegExp(r'^(?:0|63)?(9\d{9})$').firstMatch(cleaned);
      return m == null ? null : '63${m.group(1)}';
  }
}

/// `https://wa.me/<digits>?text=<message>`: WhatsApp's click-to-chat link.
Uri whatsappUri(String digits, String message) =>
    Uri.parse('https://wa.me/$digits?text=${Uri.encodeComponent(message)}');

/// `sms:+<digits>?body=<message>`: opens the phone's SMS app with the text.
Uri smsUri(String digits, String message) =>
    Uri.parse('sms:+$digits?body=${Uri.encodeComponent(message)}');

/// The link for [channel], or `null` if the number cannot be read.
Uri? sendUri(Channel channel, String phone, Currency market, String message) {
  final digits = normalizePhone(phone, market);
  if (digits == null) return null;
  return switch (channel) {
    Channel.whatsapp => whatsappUri(digits, message),
    Channel.sms => smsUri(digits, message),
  };
}
