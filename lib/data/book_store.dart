import 'package:flutter/foundation.dart';

import '../domain/book.dart';
import '../domain/money.dart';
import '../domain/reorder.dart';
import 'book_repository.dart';

/// Holds the one book the app shows and writes every change straight to the
/// phone. All the arithmetic lives in `lib/domain`; this class decides only
/// when to save, what time it is, and where ids come from.
class BookStore extends ChangeNotifier {
  BookStore(this._repository, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now,
      _book = _repository.load();

  final BookRepository _repository;
  final DateTime Function() _clock;

  Book _book;
  Book get book => _book;

  bool get isPersistent => _repository.isPersistent;

  String? _saveError;
  String? get saveError => _saveError;

  /// Quantities the cook typed over tonight's computed list. Not saved: they
  /// belong to tonight's list only and are cleared as each order is sent.
  final Map<String, int> _overrides = {};
  Map<String, int> get overrides => Map.unmodifiable(_overrides);

  OrderPlan get plan => buildPlan(_book, overrides: _overrides);

  int _sequence = 0;

  /// Unique within one phone's book, which is all an id here needs to be.
  String _newId(String prefix) {
    _sequence++;
    final stamp = _clock().microsecondsSinceEpoch.toRadixString(36);
    return '$prefix-$stamp-$_sequence';
  }

  Future<void> _commit(Book next) async {
    _book = next;
    notifyListeners();
    final ok = await _repository.save(next);
    final error = !isPersistent
        ? null
        : (ok ? null : 'This phone would not store the last change.');
    if (error != _saveError) {
      _saveError = error;
      notifyListeners();
    }
  }

  Future<void> setShopName(String name) =>
      _commit(_book.copyWith(shopName: name.trim()));

  Future<void> setCurrency(Currency c) => _commit(_book.copyWith(currency: c));

  /// Saves a supplier; a blank [Supplier.id] means a new one.
  Future<Supplier> saveSupplier(Supplier s) async {
    final saved = s.id.isEmpty
        ? Supplier(
            id: _newId('s'),
            name: s.name.trim(),
            phone: s.phone.trim(),
            channel: s.channel,
          )
        : s.copyWith(name: s.name.trim(), phone: s.phone.trim());
    await _commit(_book.withSupplier(saved));
    return saved;
  }

  Future<void> deleteSupplier(String id) => _commit(_book.withoutSupplier(id));

  /// Saves an item; a blank [Item.id] means a new one.
  Future<Item> saveItem(Item item) async {
    final saved = Item(
      id: item.id.isEmpty ? _newId('i') : item.id,
      name: item.name.trim(),
      unit: item.unit.trim(),
      parMilli: item.parMilli,
      supplierId: item.supplierId,
      packMilli: item.packMilli,
      reorderAtMilli: item.reorderAtMilli,
      lastPriceMinor: item.lastPriceMinor,
    );
    await _commit(_book.withItem(saved));
    return saved;
  }

  Future<void> deleteItem(String id) {
    _overrides.remove(id);
    return _commit(_book.withoutItem(id));
  }

  Future<void> setCount(String itemId, int? onHandMilli) =>
      _commit(_book.withCount(itemId, onHandMilli, _clock()));

  Future<void> clearCounts() {
    _overrides.clear();
    return _commit(_book.withoutCounts());
  }

  /// `null` goes back to the computed quantity; `0` drops the line.
  void setOverride(String itemId, int? qtyMilli) {
    if (qtyMilli == null) {
      _overrides.remove(itemId);
    } else {
      _overrides[itemId] = qtyMilli;
    }
    notifyListeners();
  }

  /// Logs one supplier's order the moment it is handed to WhatsApp or SMS.
  /// From then on its quantities count as on order, so the next list does
  /// not ask for them again.
  Future<PurchaseOrder> placeOrder(SupplierOrder group) async {
    final po = toPurchaseOrder(
      group,
      id: _newId('o'),
      number: _book.nextOrderNumber,
      at: _clock(),
    );
    for (final l in group.lines) {
      _overrides.remove(l.item.id);
    }
    await _commit(_book.withOrder(po));
    return po;
  }

  Future<void> receiveOrder(String orderId, List<Receipt> receipts) =>
      _commit(_book.receiveOrder(orderId, receipts, _clock()));

  Future<void> cancelOrder(String orderId) =>
      _commit(_book.cancelOrder(orderId, _clock()));

  /// Empties the book on this phone. There is no copy anywhere else, so the
  /// caller must confirm first.
  Future<void> deleteEverything() async {
    await _repository.clear();
    _overrides.clear();
    _book = Book.empty;
    notifyListeners();
  }
}
