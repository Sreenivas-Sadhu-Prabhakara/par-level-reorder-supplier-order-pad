/// CSV export of the order log: one row per order line, readable by any
/// spreadsheet. This is the backup and the price record an accountant wants.
library;

import 'book.dart';
import 'dates.dart';
import 'money.dart';
import 'quantity.dart';

const List<String> csvHeader = <String>[
  'order_no',
  'sent_date',
  'supplier',
  'status',
  'closed_date',
  'item',
  'unit',
  'qty_ordered',
  'qty_received',
  'unit_price',
  'line_total',
  'currency',
];

/// RFC 4180 quoting: wrap in quotes when the value holds a comma, quote or
/// line break, and double any quote inside. A leading `=`, `+`, `-` or `@`
/// gets a `'` so a spreadsheet does not run a supplier name as a formula.
String csvField(String v) {
  var s = v;
  if (s.isNotEmpty && '=+-@'.contains(s[0])) s = "'$s";
  if (s.contains(RegExp(r'[",\r\n]'))) {
    s = '"${s.replaceAll('"', '""')}"';
  }
  return s;
}

String ordersCsv(Book book) {
  final rows = <List<String>>[csvHeader];
  for (final o in book.orders) {
    for (final l in o.lines) {
      final cost = l.actualCostMinor;
      rows.add([
        '${o.number}',
        isoDate(o.sentAt),
        o.supplierName,
        o.status.name,
        o.closedAt == null ? '' : isoDate(o.closedAt!),
        l.itemName,
        l.unit,
        formatQty(l.qtyMilli),
        l.receivedMilli == null ? '' : formatQty(l.receivedMilli!),
        l.unitPriceMinor == null ? '' : minorToDecimal(l.unitPriceMinor!),
        cost == null ? '' : minorToDecimal(cost),
        book.currency.code,
      ]);
    }
  }
  return '${rows.map((r) => r.map(csvField).join(',')).join('\r\n')}\r\n';
}
