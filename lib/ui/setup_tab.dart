import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/book.dart';
import '../domain/export.dart';
import '../domain/messages.dart';
import '../domain/money.dart';
import '../domain/quantity.dart';
import 'app_scope.dart';
import 'common.dart';

/// Done once and touched rarely: the shop, suppliers, items and par levels,
/// plus export and delete.
class SetupTab extends StatefulWidget {
  const SetupTab({super.key});

  @override
  State<SetupTab> createState() => _SetupTabState();
}

class _SetupTabState extends State<SetupTab> {
  late final TextEditingController _shop = TextEditingController(
    text: BookScope.read(context).book.shopName,
  );

  @override
  void dispose() {
    _shop.dispose();
    super.dispose();
  }

  void _open(Widget screen) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    final c = book.currency;
    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: TextField(
            controller: _shop,
            decoration: const InputDecoration(
              labelText: 'Kitchen name (shown in orders)',
            ),
            onChanged: store.setShopName,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: SegmentedButton<Currency>(
            segments: const [
              ButtonSegment(value: Currency.inr, label: Text('₹ India')),
              ButtonSegment(value: Currency.php, label: Text('₱ Philippines')),
            ],
            selected: {c},
            onSelectionChanged: (v) => store.setCurrency(v.first),
          ),
        ),
        SectionHeader(
          'Suppliers',
          trailing: TextButton.icon(
            onPressed: () => _open(const SupplierForm()),
            icon: const Icon(Icons.add),
            label: const Text('Add supplier'),
          ),
        ),
        if (book.suppliers.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text('Add the vendors you order from, with their number.'),
          ),
        for (final s in book.suppliers)
          ListTile(
            leading: Icon(
              s.channel == Channel.sms
                  ? Icons.sms_outlined
                  : Icons.chat_outlined,
            ),
            title: Text(s.name),
            subtitle: Text(
              '${s.channel.label} · ${s.phone.isEmpty ? 'no number' : s.phone}'
              '${s.phone.isNotEmpty && normalizePhone(s.phone, c) == null ? ' · check number' : ''}',
            ),
            onTap: () => _open(SupplierForm(supplier: s)),
          ),
        SectionHeader(
          'Items and par levels',
          trailing: TextButton.icon(
            onPressed: () => _open(const ItemForm()),
            icon: const Icon(Icons.add),
            label: const Text('Add item'),
          ),
        ),
        if (book.items.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Add each item you stock with its par level: how much you want '
              'on the shelf after a delivery.',
            ),
          ),
        for (final i in book.items)
          ListTile(
            title: Text(i.name),
            subtitle: Text(
              [
                'par ${formatQtyUnit(i.parMilli, i.unit)}',
                if (i.packMilli > 0) 'pack ${formatQty(i.packMilli)}',
                if (i.reorderAtMilli != null)
                  'reorder at ${formatQty(i.reorderAtMilli!)}',
                book.supplierById(i.supplierId)?.name ?? 'no supplier',
              ].join(' · '),
            ),
            trailing: i.lastPriceMinor == null
                ? null
                : Text(perUnit(i.lastPriceMinor!, c, i.unit)),
            onTap: () => _open(ItemForm(item: i)),
          ),
        const SectionHeader('Your data'),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Everything is kept on this phone only. There is no account and '
            'no cloud copy, so export the order log now and then as a backup.',
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: OutlinedButton(
            onPressed: book.orders.isEmpty
                ? null
                : () async {
                    await Clipboard.setData(
                      ClipboardData(text: ordersCsv(book)),
                    );
                    if (context.mounted) {
                      showMessage(context, 'Order log copied as CSV.');
                    }
                  },
            child: const Text('Copy order log as CSV'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: TextButton(
            onPressed: () async {
              if (await confirm(
                context,
                title: 'Delete everything?',
                body:
                    'Suppliers, items, counts and every logged order are '
                    'removed from this phone. There is no other copy.',
                action: 'Delete',
              )) {
                await store.deleteEverything();
                _shop.clear();
              }
            },
            child: const Text('Delete all data'),
          ),
        ),
      ],
    );
  }
}

class SupplierForm extends StatefulWidget {
  const SupplierForm({this.supplier, super.key});

  final Supplier? supplier;

  @override
  State<SupplierForm> createState() => _SupplierFormState();
}

class _SupplierFormState extends State<SupplierForm> {
  late final _name = TextEditingController(text: widget.supplier?.name);
  late final _phone = TextEditingController(text: widget.supplier?.phone);
  late Channel _channel = widget.supplier?.channel ?? Channel.whatsapp;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final c = store.book.currency;
    final phone = _phone.text.trim();
    final phoneBad = phone.isNotEmpty && normalizePhone(phone, c) == null;
    final ok = _name.text.trim().isNotEmpty && !phoneBad;
    final existing = widget.supplier;

    return Scaffold(
      appBar: AppBar(
        title: Text(existing == null ? 'New supplier' : 'Supplier'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _name,
            autofocus: existing == null,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Name'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              labelText: 'Mobile number',
              helperText: c == Currency.inr
                  ? '10-digit mobile, or +country code'
                  : '09XX XXX XXXX, or +country code',
              errorText: phoneBad
                  ? 'Cannot read this as a mobile number'
                  : null,
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),
          const Text('Send orders by'),
          const SizedBox(height: 6),
          SegmentedButton<Channel>(
            segments: [
              for (final ch in Channel.values)
                ButtonSegment(value: ch, label: Text(ch.label)),
            ],
            selected: {_channel},
            onSelectionChanged: (v) => setState(() => _channel = v.first),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: !ok
                ? null
                : () async {
                    await store.saveSupplier(
                      Supplier(
                        id: existing?.id ?? '',
                        name: _name.text,
                        phone: _phone.text,
                        channel: _channel,
                      ),
                    );
                    if (context.mounted) Navigator.pop(context);
                  },
            child: const Text('Save'),
          ),
          if (existing != null) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: () async {
                if (await confirm(
                  context,
                  title: 'Delete ${existing.name}?',
                  body:
                      'Their items stay, with no supplier. Past orders '
                      'keep their name.',
                  action: 'Delete',
                )) {
                  await store.deleteSupplier(existing.id);
                  if (context.mounted) Navigator.pop(context);
                }
              },
              child: const Text('Delete supplier'),
            ),
          ],
        ],
      ),
    );
  }
}

class ItemForm extends StatefulWidget {
  const ItemForm({this.item, super.key});

  final Item? item;

  @override
  State<ItemForm> createState() => _ItemFormState();
}

class _ItemFormState extends State<ItemForm> {
  late final Item? _i = widget.item;
  late final _name = TextEditingController(text: _i?.name);
  late final _unit = TextEditingController(text: _i?.unit ?? 'kg');
  late final _par = TextEditingController(text: _q(_i?.parMilli));
  late final _pack = TextEditingController(
    text: _i == null || _i.packMilli == 0 ? '' : formatQty(_i.packMilli),
  );
  late final _reorderAt = TextEditingController(text: _q(_i?.reorderAtMilli));
  late final _price = TextEditingController(
    text: _i?.lastPriceMinor == null ? '' : minorToInput(_i!.lastPriceMinor!),
  );
  late String _supplierId = _i?.supplierId ?? '';

  static String _q(int? m) => m == null ? '' : formatQty(m);

  @override
  void dispose() {
    for (final c in [_name, _unit, _par, _pack, _reorderAt, _price]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Blank is allowed (→ `null`); unreadable is an error.
  (int?, bool) _opt(TextEditingController c, int? Function(String) parse) {
    final t = c.text.trim();
    if (t.isEmpty) return (null, true);
    final v = parse(t);
    return (v, v != null);
  }

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    final c = book.currency;
    final unit = _unit.text.trim();

    final par = parseQty(_par.text);
    final (pack, packOk) = _opt(_pack, parseQty);
    final (reorderAt, reorderOk) = _opt(_reorderAt, parseQty);
    final (price, priceOk) = _opt(_price, parseMoney);
    final reorderAboveParOrEqual =
        reorderAt != null && par != null && reorderAt >= par;
    final ok =
        _name.text.trim().isNotEmpty &&
        par != null &&
        par > 0 &&
        packOk &&
        reorderOk &&
        priceOk &&
        !reorderAboveParOrEqual;
    final supplierKnown = book.supplierById(_supplierId) != null;

    InputDecoration qty(String label, String? help, bool bad) =>
        InputDecoration(
          labelText: label,
          helperText: help,
          helperMaxLines: 3,
          suffixText: unit,
          errorText: bad ? 'Up to 3 decimals' : null,
        );

    return Scaffold(
      appBar: AppBar(title: Text(_i == null ? 'New item' : 'Item')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _name,
            autofocus: _i == null,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Item'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _unit,
            decoration: const InputDecoration(
              labelText: 'Unit',
              helperText: 'kg, L, pcs, tray, bunch…',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: supplierKnown ? _supplierId : '',
            decoration: const InputDecoration(labelText: 'Supplier'),
            items: [
              const DropdownMenuItem(value: '', child: Text('None yet')),
              for (final s in book.suppliers)
                DropdownMenuItem(value: s.id, child: Text(s.name)),
            ],
            onChanged: (v) => setState(() => _supplierId = v ?? ''),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _par,
            keyboardType: decimalKeyboard,
            inputFormatters: numberInput,
            decoration: qty(
              'Par level',
              'How much you want on the shelf after a delivery.',
              _par.text.isNotEmpty && par == null,
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _pack,
            keyboardType: decimalKeyboard,
            inputFormatters: numberInput,
            decoration: qty(
              'Order in packs of (optional)',
              'A 5 kg sack, a tray of 30. Orders round up to whole packs.',
              !packOk,
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _reorderAt,
            keyboardType: decimalKeyboard,
            inputFormatters: numberInput,
            decoration:
                qty(
                  'Reorder at (optional)',
                  'Only order once stock falls to this. Blank: top up whenever '
                      'below par.',
                  !reorderOk,
                ).copyWith(
                  errorText: reorderAboveParOrEqual
                      ? 'Must be below the par level'
                      : (reorderOk ? null : 'Up to 3 decimals'),
                ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _price,
            keyboardType: decimalKeyboard,
            inputFormatters: numberInput,
            decoration: InputDecoration(
              labelText:
                  'Last price per ${unit.isEmpty ? 'unit' : unit} (optional)',
              helperText: 'Filled in for you when you receive an order.',
              prefixText: c.symbol,
              errorText: priceOk ? null : 'Up to 2 decimals',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: !ok
                ? null
                : () async {
                    await store.saveItem(
                      Item(
                        id: _i?.id ?? '',
                        name: _name.text,
                        unit: _unit.text,
                        parMilli: par,
                        supplierId: _supplierId,
                        packMilli: pack ?? 0,
                        reorderAtMilli: reorderAt,
                        lastPriceMinor: price,
                      ),
                    );
                    if (context.mounted) Navigator.pop(context);
                  },
            child: const Text('Save'),
          ),
          if (_i != null) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: () async {
                if (await confirm(
                  context,
                  title: 'Delete ${_i.name}?',
                  body:
                      'Its count goes too. Past orders and their prices '
                      'stay in the log.',
                  action: 'Delete',
                )) {
                  await store.deleteItem(_i.id);
                  if (context.mounted) Navigator.pop(context);
                }
              },
              child: const Text('Delete item'),
            ),
          ],
        ],
      ),
    );
  }
}
