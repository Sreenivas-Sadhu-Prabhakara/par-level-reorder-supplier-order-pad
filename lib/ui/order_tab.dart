import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/book.dart';
import '../domain/messages.dart';
import '../domain/money.dart';
import '../domain/quantity.dart';
import '../domain/reorder.dart';
import 'app_scope.dart';
import 'common.dart';

/// Tonight's purchase list, one card per supplier, each with one button that
/// logs the order and hands the message to WhatsApp or SMS.
class OrderTab extends StatelessWidget {
  const OrderTab({required this.onSetup, super.key});

  final VoidCallback onSetup;

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    final plan = store.plan;
    final c = book.currency;

    if (book.items.isEmpty) {
      return EmptyNote(
        'Nothing to order from yet. Add suppliers and items in Setup.',
        action: FilledButton(onPressed: onSetup, child: const Text('Setup')),
      );
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        if (plan.notCounted.isNotEmpty)
          Card(
            color: Theme.of(context).colorScheme.secondaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                '${plan.notCounted.length} not counted, so left off: '
                '${plan.notCounted.map((i) => i.name).join(', ')}.',
              ),
            ),
          ),
        if (plan.isEmpty)
          const EmptyNote(
            'Nothing to order. Everything counted is at or above par, '
            'counting what is already on order.',
          )
        else ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              'Estimated ${formatMoney(plan.estTotalMinor, c)} at last prices. '
              'Tap a line to change it.',
            ),
          ),
          for (final g in plan.groups) _SupplierCard(group: g),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: OutlinedButton.icon(
            onPressed: () => _addExtra(context),
            icon: const Icon(Icons.add),
            label: const Text('Add an item to tonight\'s order'),
          ),
        ),
      ],
    );
  }

  Future<void> _addExtra(BuildContext context) async {
    final store = BookScope.read(context);
    final item = await showDialog<Item>(
      context: context,
      builder: (c) => SimpleDialog(
        title: const Text('Which item?'),
        children: [
          for (final i in store.book.items)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(c, i),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(i.name),
              ),
            ),
        ],
      ),
    );
    if (item == null || !context.mounted) return;
    final qty = await askQuantity(
      context,
      title: item.name,
      unit: item.unit,
      initial: item.packMilli > 0 ? item.packMilli : null,
    );
    if (qty != null && qty > 0) store.setOverride(item.id, qty);
  }
}

class _SupplierCard extends StatelessWidget {
  const _SupplierCard({required this.group});

  final SupplierOrder group;

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final c = store.book.currency;
    final s = group.supplier;
    final theme = Theme.of(context);
    final unpriced = group.unpricedLines;

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              title: Text(
                s?.name ?? 'No supplier set',
                style: theme.textTheme.titleLarge,
              ),
              subtitle: Text(
                s == null
                    ? 'Choose a supplier for these items in Setup to send them.'
                    : '${s.channel.label} · ${s.phone.isEmpty ? 'no number' : s.phone}',
              ),
            ),
            for (final l in group.lines) _LineTile(line: l),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Text(
                'Est. ${formatMoney(group.estTotalMinor, c)}'
                '${unpriced == 0 ? '' : ' + $unpriced unpriced'}',
                style: theme.textTheme.titleMedium,
              ),
            ),
            if (s != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: FilledButton.icon(
                        onPressed: () => _send(context, s, copyOnly: false),
                        icon: const Icon(Icons.send),
                        label: Text('Send ${s.channel.label}'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: OutlinedButton(
                        onPressed: () => _send(context, s, copyOnly: true),
                        child: const Text('Log & copy'),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Logs the order first, then hands it over. If the other app cannot be
  /// opened the message is copied, so the order is never lost in between.
  Future<void> _send(
    BuildContext context,
    Supplier s, {
    required bool copyOnly,
  }) async {
    final store = BookScope.read(context);
    final openUri = BookScope.opener(context);
    final book = store.book;
    Uri? uri;
    if (!copyOnly) {
      uri = sendUri(s.channel, s.phone, book.currency, '');
      if (uri == null) {
        showMessage(
          context,
          'Add a mobile number for ${s.name} in Setup '
          '(or use +country code).',
        );
        return;
      }
    }
    final po = await store.placeOrder(group);
    final text = messageForOrder(po, book.shopName);
    var opened = false;
    if (!copyOnly) {
      opened = await openUri(sendUri(s.channel, s.phone, book.currency, text)!);
    }
    if (!opened) await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    showMessage(
      context,
      opened
          ? 'Order #${po.number} logged and opened in ${s.channel.label}.'
          : copyOnly
          ? 'Order #${po.number} logged and copied.'
          : 'Could not open ${s.channel.label}. Order #${po.number} logged '
                'and copied — paste it to ${s.name}.',
    );
  }
}

class _LineTile extends StatelessWidget {
  const _LineTile({required this.line});

  final PlanLine line;

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final c = store.book.currency;
    final item = line.item;
    final overridden = store.overrides.containsKey(item.id);
    final facts = [
      'on hand ${formatQty(line.onHandMilli)}',
      if (line.onOrderMilli > 0) 'on order ${formatQty(line.onOrderMilli)}',
      'par ${formatQty(item.parMilli)}',
      if (item.packMilli > 0) 'pack ${formatQty(item.packMilli)}',
      if (overridden) 'changed by you',
    ].join(' · ');
    final cost = line.estCostMinor;

    return ListTile(
      title: Text(item.name),
      subtitle: Text(facts),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            formatQtyUnit(line.orderMilli, item.unit),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text(cost == null ? 'no price' : formatMoney(cost, c)),
        ],
      ),
      onTap: () => _edit(context),
    );
  }

  Future<void> _edit(BuildContext context) async {
    final store = BookScope.read(context);
    final item = line.item;
    final qty = await askQuantity(
      context,
      title: item.name,
      unit: item.unit,
      initial: line.orderMilli,
      help: 'Enter 0 to leave it off tonight.',
    );
    if (qty == null) return;
    store.setOverride(item.id, qty);
  }
}
