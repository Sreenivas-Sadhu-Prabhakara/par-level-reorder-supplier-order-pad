import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/book.dart';
import '../domain/dates.dart';
import '../domain/messages.dart';
import '../domain/money.dart';
import '../domain/prices.dart';
import '../domain/quantity.dart';
import 'app_scope.dart';
import 'common.dart';

/// Every order sent, and the price history the received ones build.
class LogTab extends StatefulWidget {
  const LogTab({super.key});

  @override
  State<LogTab> createState() => _LogTabState();
}

class _LogTabState extends State<LogTab> {
  bool _prices = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Orders')),
              ButtonSegment(value: true, label: Text('Prices')),
            ],
            selected: {_prices},
            onSelectionChanged: (v) => setState(() => _prices = v.first),
          ),
        ),
        Expanded(child: _prices ? const _PriceList() : const _OrderList()),
      ],
    );
  }
}

String statusLabel(OrderStatus s) => switch (s) {
  OrderStatus.open => 'Open',
  OrderStatus.received => 'Received',
  OrderStatus.cancelled => 'Cancelled',
};

class _OrderList extends StatelessWidget {
  const _OrderList();

  @override
  Widget build(BuildContext context) {
    final book = BookScope.of(context).book;
    if (book.orders.isEmpty) {
      return const EmptyNote(
        'No orders yet. Each order you send from the Order tab is logged '
        'here, so you can mark it received and record what it cost.',
      );
    }
    final c = book.currency;
    final orders = book.orders.reversed.toList();
    return ListView.separated(
      itemCount: orders.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, i) {
        final o = orders[i];
        final total = o.actualTotalMinor ?? o.estTotalMinor;
        final money = total == null
            ? ''
            : ' · ${o.actualTotalMinor == null ? 'est ' : ''}'
                  '${formatMoney(total, c)}';
        return ListTile(
          title: Text('#${o.number} ${o.supplierName}'),
          subtitle: Text(
            '${formatDateTime(o.sentAt)} · ${o.lines.length} '
            '${o.lines.length == 1 ? 'line' : 'lines'}$money',
          ),
          trailing: Chip(label: Text(statusLabel(o.status))),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(builder: (_) => OrderScreen(orderId: o.id)),
          ),
        );
      },
    );
  }
}

class _PriceList extends StatelessWidget {
  const _PriceList();

  @override
  Widget build(BuildContext context) {
    final book = BookScope.of(context).book;
    final c = book.currency;
    final rows = [
      for (final i in book.items)
        if (priceStats(priceHistory(book, i.id)) case final s?) (i, s),
    ];
    if (rows.isEmpty) {
      return const EmptyNote(
        'No price history yet. When a delivery arrives, open its order in '
        'the log, enter what each line cost, and mark it received.',
      );
    }
    return ListView.separated(
      itemCount: rows.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, n) {
        final (item, s) = rows[n];
        final change = s.changeBp;
        return ListTile(
          title: Text(item.name),
          subtitle: Text(
            'avg ${perUnit(s.weightedAverage, c, item.unit)} · '
            '${s.count} ${s.count == 1 ? 'delivery' : 'deliveries'}',
          ),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                perUnit(s.last, c, item.unit),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (change != null) Text(formatChangeBp(change)),
            ],
          ),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => ItemPriceScreen(itemId: item.id),
            ),
          ),
        );
      },
    );
  }
}

/// One order: what was asked for, and — while it is open — the form to
/// record what arrived and what it cost.
class OrderScreen extends StatefulWidget {
  const OrderScreen({required this.orderId, super.key});

  final String orderId;

  @override
  State<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends State<OrderScreen> {
  final Map<String, TextEditingController> _qty = {};
  final Map<String, TextEditingController> _price = {};

  @override
  void dispose() {
    for (final c in [..._qty.values, ..._price.values]) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _qtyFor(OrderLine l) => _qty.putIfAbsent(
    l.itemId,
    () => TextEditingController(text: formatQty(l.qtyMilli)),
  );

  TextEditingController _priceFor(OrderLine l) =>
      _price.putIfAbsent(l.itemId, TextEditingController.new);

  /// Receipts from the form, or `null` if any field is unreadable.
  List<Receipt>? _receipts(PurchaseOrder o) {
    final out = <Receipt>[];
    for (final l in o.lines) {
      final q = parseQty(_qtyFor(l).text);
      final pText = _priceFor(l).text.trim();
      final p = pText.isEmpty ? null : parseMoney(pText);
      if (q == null || (pText.isNotEmpty && p == null)) return null;
      out.add(Receipt(itemId: l.itemId, receivedMilli: q, unitPriceMinor: p));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    final o = book.orderById(widget.orderId);
    if (o == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyNote('Order not found.'),
      );
    }
    final c = book.currency;
    final theme = Theme.of(context);
    final receipts = o.isOpen ? _receipts(o) : null;

    return Scaffold(
      appBar: AppBar(title: Text('#${o.number} ${o.supplierName}')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text(
            '${statusLabel(o.status)} · sent ${formatDateTime(o.sentAt)} '
            'by ${o.channel.label}'
            '${o.closedAt == null ? '' : ' · closed ${formatDateTime(o.closedAt!)}'}',
          ),
          const SizedBox(height: 12),
          if (o.isOpen) ...[
            Text(
              'When the goods arrive, check each line, enter the price per '
              'unit on the bill, and mark it received. Prices are optional; '
              'they build the price history.',
              style: theme.textTheme.bodyMedium,
            ),
            for (final l in o.lines) _receiveRow(l, c),
          ] else
            for (final l in o.lines) _closedRow(l, c, theme),
          const Divider(height: 32),
          if (o.actualTotalMinor != null)
            Text(
              'Paid ${formatMoney(o.actualTotalMinor!, c)}',
              style: theme.textTheme.titleLarge,
            ),
          if (o.estTotalMinor != null)
            Text('Estimated at sending: ${formatMoney(o.estTotalMinor!, c)}'),
          const SizedBox(height: 16),
          if (o.isOpen) ...[
            FilledButton(
              onPressed: receipts == null
                  ? null
                  : () async {
                      await store.receiveOrder(o.id, receipts);
                      if (context.mounted) {
                        showMessage(context, 'Order #${o.number} received.');
                      }
                    },
              child: const Text('Mark received'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => _resend(o),
              child: Text('Send again by ${o.channel.label}'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () async {
                if (await confirm(
                  context,
                  title: 'Cancel order #${o.number}?',
                  body:
                      'Its items stop counting as on order and will show '
                      'up on the next list again.',
                  action: 'Cancel order',
                )) {
                  await store.cancelOrder(o.id);
                }
              },
              child: const Text('Cancel order'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _receiveRow(OrderLine l, Currency c) {
    final q = _qtyFor(l);
    final p = _priceFor(l);
    final qBad = parseQty(q.text) == null;
    final pBad = p.text.trim().isNotEmpty && parseMoney(p.text) == null;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${l.itemName} — ordered ${formatQtyUnit(l.qtyMilli, l.unit)}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: q,
                  keyboardType: decimalKeyboard,
                  inputFormatters: numberInput,
                  decoration: InputDecoration(
                    labelText: 'Received',
                    suffixText: l.unit,
                    errorText: qBad ? 'Up to 3 decimals' : null,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: p,
                  keyboardType: decimalKeyboard,
                  inputFormatters: numberInput,
                  decoration: InputDecoration(
                    labelText: 'Price per ${l.unit.isEmpty ? 'unit' : l.unit}',
                    prefixText: c.symbol,
                    hintText: l.estPriceMinor == null
                        ? null
                        : minorToInput(l.estPriceMinor!),
                    errorText: pBad ? 'Up to 2 decimals' : null,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _closedRow(OrderLine l, Currency c, ThemeData theme) {
    final got = l.receivedMilli;
    final cost = l.actualCostMinor;
    final short = got != null && got != l.qtyMilli
        ? ' · received ${formatQtyUnit(got, l.unit)}'
        : '';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(l.itemName),
      subtitle: Text(
        'ordered ${formatQtyUnit(l.qtyMilli, l.unit)}$short'
        '${l.unitPriceMinor == null ? '' : ' · ${perUnit(l.unitPriceMinor!, c, l.unit)}'}',
      ),
      trailing: Text(
        cost == null ? '—' : formatMoney(cost, c),
        style: theme.textTheme.titleMedium,
      ),
    );
  }

  Future<void> _resend(PurchaseOrder o) async {
    final store = BookScope.read(context);
    final openUri = BookScope.opener(context);
    final book = store.book;
    final text = messageForOrder(o, book.shopName);
    final phone = book.supplierById(o.supplierId)?.phone ?? '';
    final uri = sendUri(o.channel, phone, book.currency, text);
    final opened = uri != null && await openUri(uri);
    if (!opened) await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    showMessage(
      context,
      opened
          ? 'Opened ${o.channel.label}.'
          : 'Could not open it — message copied.',
    );
  }
}

/// Every price paid for one item, newest first, with the summary on top.
class ItemPriceScreen extends StatelessWidget {
  const ItemPriceScreen({required this.itemId, super.key});

  final String itemId;

  @override
  Widget build(BuildContext context) {
    final book = BookScope.of(context).book;
    final item = book.itemById(itemId);
    final history = priceHistory(book, itemId);
    final s = priceStats(history);
    if (item == null || s == null) {
      return Scaffold(appBar: AppBar(), body: const EmptyNote('No prices.'));
    }
    final c = book.currency;
    final u = item.unit;
    final change = s.changeBp;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text('${item.name} prices')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text(
            'Last ${perUnit(s.last, c, u)}',
            style: theme.textTheme.titleLarge,
          ),
          if (change != null)
            Text('${formatChangeBp(change)} on the delivery before'),
          const SizedBox(height: 8),
          Text(
            'Average ${perUnit(s.weightedAverage, c, u)}, weighted by quantity',
          ),
          Text(
            'Lowest ${perUnit(s.min, c, u)} · highest ${perUnit(s.max, c, u)}',
          ),
          if (s.lastBySupplier.length > 1) ...[
            const SectionHeader('Latest by supplier'),
            for (final e in s.lastBySupplier.entries)
              Text('${e.key}: ${perUnit(e.value, c, u)}'),
          ],
          const SectionHeader('Deliveries'),
          for (final p in history.reversed)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(perUnit(p.unitPriceMinor, c, u)),
              subtitle: Text(
                '${formatDate(p.at)} · #${p.orderNumber} ${p.supplierName} · '
                '${formatQtyUnit(p.qtyMilli, u)}',
              ),
            ),
        ],
      ),
    );
  }
}
