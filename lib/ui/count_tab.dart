import 'package:flutter/material.dart';

import '../domain/book.dart';
import '../domain/quantity.dart';
import 'app_scope.dart';
import 'common.dart';

/// Tonight's stock count: one field per item, grouped the way the shelves
/// usually are — by who supplies them. Blank means "not counted".
class CountTab extends StatelessWidget {
  const CountTab({required this.onDone, super.key});

  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    if (book.items.isEmpty) {
      return const EmptyNote(
        'No items yet. Add your suppliers and the items you stock, with a par '
        'level for each, in Setup.',
      );
    }

    final groups = <(String, List<Item>)>[
      for (final s in book.suppliers)
        (s.name, book.items.where((i) => i.supplierId == s.id).toList()),
      (
        'No supplier set',
        book.items
            .where((i) => book.supplierById(i.supplierId) == null)
            .toList(),
      ),
    ].where((g) => g.$2.isNotEmpty);

    final counted = book.items
        .where((i) => book.counts.containsKey(i.id))
        .length;

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Text(
            'Enter what is on the shelf now. $counted of ${book.items.length} '
            'counted.',
          ),
        ),
        for (final (name, items) in groups) ...[
          SectionHeader(name),
          for (final item in items)
            _CountRow(
              key: ValueKey(item.id),
              item: item,
              count: book.counts[item.id],
              onOrderMilli: book.onOrderMilli(item.id),
            ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: counted == 0
                      ? null
                      : () async {
                          if (await confirm(
                            context,
                            title: 'Clear all counts?',
                            body: 'Every item goes back to "not counted".',
                            action: 'Clear',
                          )) {
                            await store.clearCounts();
                          }
                        },
                  child: const Text('Clear counts'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: onDone,
                  child: const Text('See order'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CountRow extends StatefulWidget {
  const _CountRow({
    required this.item,
    required this.count,
    required this.onOrderMilli,
    super.key,
  });

  final Item item;
  final StockCount? count;
  final int onOrderMilli;

  @override
  State<_CountRow> createState() => _CountRowState();
}

class _CountRowState extends State<_CountRow> {
  late final TextEditingController _controller = TextEditingController(
    text: _text(widget.count),
  );

  static String _text(StockCount? c) =>
      c == null ? '' : formatQty(c.onHandMilli);

  @override
  void didUpdateWidget(_CountRow old) {
    super.didUpdateWidget(old);
    // Follow changes made elsewhere (a delivery received, counts cleared)
    // without fighting the cook's typing.
    final typed = _controller.text.trim().isEmpty
        ? null
        : parseQty(_controller.text);
    if (typed != widget.count?.onHandMilli) {
      _controller.text = _text(widget.count);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _changed(String text) {
    final store = BookScope.read(context);
    if (text.trim().isEmpty) {
      store.setCount(widget.item.id, null);
    } else {
      final v = parseQty(text);
      if (v != null) store.setCount(widget.item.id, v);
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final invalid =
        _controller.text.trim().isNotEmpty &&
        parseQty(_controller.text) == null;
    final facts = [
      'par ${formatQtyUnit(item.parMilli, item.unit)}',
      if (widget.onOrderMilli > 0)
        'on order ${formatQtyUnit(widget.onOrderMilli, item.unit)}',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.name, style: Theme.of(context).textTheme.titleMedium),
                Text(facts, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          SizedBox(
            width: 128,
            child: Semantics(
              label: '${item.name} on hand',
              child: TextField(
                controller: _controller,
                keyboardType: decimalKeyboard,
                inputFormatters: numberInput,
                textAlign: TextAlign.end,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  hintText: '—',
                  suffixText: item.unit,
                  errorText: invalid ? 'Check' : null,
                  isDense: true,
                ),
                onChanged: _changed,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
