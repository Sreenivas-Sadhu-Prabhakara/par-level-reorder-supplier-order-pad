# Par-Level Reorder & Supplier Order Pad

An offline Android and iOS app for cafes, restaurants, cloud kitchens and caterers. Set a
par level for each item, count the shelves at close, and the app produces tonight's
purchase list **grouped by supplier**, opens WhatsApp or SMS with each supplier's order
written out, and **logs every order** so the prices on the bills build a price history.

Part of [Open MSME](https://sreenivas-sadhu-prabhakara.github.io/openmsme/) (catalog entry
MSME-105). Explainer site: <https://sreenivas-sadhu-prabhakara.github.io/par-level-reorder-supplier-order-pad/>.

## What it does

- **Par levels, pack sizes, reorder triggers.** Each item has a unit (kg, L, pcs, tray,
  bunch…), a supplier, a par level, and optionally a pack size to round up to and a
  reorder point to wait for.
- **Tonight's count.** One field per item, grouped by supplier. Blank means *not counted*;
  uncounted items are listed and left off the order, never guessed.
- **Tonight's order, per supplier.** `par − (on hand + on order)`, rounded up to whole
  packs, with an estimate at each item's last price. Any line can be changed or dropped, and
  an extra item added, before sending.
- **Send on WhatsApp or SMS.** One tap logs the order and opens the user's own WhatsApp
  (`https://wa.me/<number>?text=…`) or SMS app (`sms:` link) with a numbered order message
  and the supplier's number filled in. If the other app will not open, the message is copied
  to the clipboard instead. The app itself sends nothing.
- **On-order aware.** Sent-but-not-received quantities count toward par, so a recount
  before the delivery does not order the same goods twice. Cancelling an order releases them.
- **Receive and price.** When goods arrive, enter what actually came and the price per unit
  on the bill. The order is closed, the item's last price updated, and the received quantity
  added to the shelf count.
- **Price history.** Per item: last price, change on the previous delivery, lowest,
  highest, a quantity-weighted average, and the latest price per supplier.
- **CSV export.** The whole order log, one row per line, to the clipboard.

## Who it's for

Cafes, restaurants, cloud kitchens and caterers in India and the Philippines that buy from
a handful of local vendors and order by WhatsApp or SMS every night — today from memory,
with no record of what was ordered or at what price.

## The rules it implements

There is no statutory rule behind kitchen ordering (catalog: *"No direct hook; UPI/e-wallet
payment optional"*). The rules below are the ones the app computes, each in `lib/domain/`
and covered by tests.

| Rule | Where | What exactly |
| --- | --- | --- |
| Par-level reorder | `reorder.dart` | Due when `on hand + on order < par` (or `≤ reorder-at` if set); order `par − (on hand + on order)` rounded **up** to a whole pack. Par 0 = never ordered. |
| On-order netting | `book.dart` `onOrderMilli` | Sum of lines in orders sent and not yet received or cancelled. |
| Receiving | `book.dart` `receiveOrder` | Received qty and unit price per line; priced lines become the item's last price; received qty is added to an existing count only. |
| Exact quantities | `quantity.dart` | Integer thousandths of a unit (2.5 kg = 2500); at most 3 decimals accepted. |
| Exact money | `money.dart` | Integer paise / centavos. Line cost = `qty_milli × price / 1000`, rounded half up. Indian (`1,23,456`) and western (`123,456`) digit grouping. |
| Weighted average price | `prices.dart` | `Σ(qty × price) ÷ Σ qty`, rounded half up; change in basis points vs the previous delivery. |
| Indian mobile numbers | `messages.dart` | 10 digits starting 6–9, optional leading `0` or `91` → `91XXXXXXXXXX`. |
| Philippine mobile numbers | `messages.dart` | `09XXXXXXXXX`, `9XXXXXXXXX` or `639XXXXXXXXX` → `639XXXXXXXXX`. |
| Any other number | `messages.dart` | `+` or `00` followed by 8–15 digits (the E.164 maximum), taken as written. |
| WhatsApp click-to-chat | `messages.dart` | `https://wa.me/<international digits>?text=<percent-encoded message>`. |
| CSV | `export.dart` | RFC 4180 quoting; cells starting `= + - @` are prefixed with `'` so spreadsheets do not run them as formulas. |

## Install and run

Flutter 3.44 or newer (Dart 3.12).

```sh
flutter pub get
flutter run                 # on a connected phone or emulator

flutter test                # domain rules + store + an end-to-end widget test
flutter analyze

flutter build apk --release # Android
flutter build ios --release # iOS, on a Mac with Xcode
```

### Code layout

```
lib/domain/  pure Dart: every rule, no Flutter imports (a test enforces this)
lib/data/    shared_preferences persistence and the store (ChangeNotifier)
lib/ui/      four tabs: Count, Order, Log (orders + prices), Setup
test/        table-driven unit tests per rule, store tests, widget test
docs/        the GitHub Pages explainer
```

### Dependencies

| Dependency | Why |
| --- | --- |
| `shared_preferences` | Smallest well-known local store on both platforms; the book is one JSON document under `par_order_pad.book.v1`. A damaged document is set aside under `….damaged`, not overwritten. |
| `url_launcher` | The only way to hand a `wa.me` or `sms:` link to the phone's own WhatsApp or SMS app. |
| `flutter_lints` | Lint rules, development only. |

No HTTP client, analytics, crash reporting or state-management package. The app makes no
network calls of its own; a test fails the build if one appears in `lib/`.

## Scope and accuracy — what it does NOT do

- **It does not send messages.** It opens WhatsApp or the SMS app with the text and number
  filled in; the user presses send. Delivery is up to that app. The order is logged the
  moment the hand-off is attempted, so an order the user then does not send must be
  cancelled in the log.
- **SMS body on iOS.** The link uses `sms:+<number>?body=…`. Some iOS versions may open
  Messages without the text; *Log & copy* puts it on the clipboard for that case.
- **Phone numbers.** Local formats are read for India and the Philippines only, following
  the selected currency. A Bengaluru landline written `080 …` is indistinguishable from a
  mobile by format alone and will be accepted; WhatsApp will simply not find it. Numbers
  from other countries need their `+` code.
- **No payments.** Paying suppliers by UPI, GCash or Maya is out of scope (the catalog marks
  it optional); it stays in those apps.
- **No forecasting.** Par levels are set and adjusted by the kitchen. The app does not
  learn from sales, track usage between counts, or handle recipes, yields, wastage or
  expiry.
- **No invoices or tax.** It does not read or produce supplier bills or GST/VAT documents.
  Prices are what the user types from the bill.
- **One phone, no sync, no automatic backup.** If the phone is lost or reset, the book goes
  with it. The CSV export is the backup.
- **Tonight's edits are not saved.** Quantities changed on the Order tab live until the
  order is sent or the app is closed; the count itself is saved as typed.
- **English interface only.**

MIT licensed — see [LICENSE](LICENSE).
