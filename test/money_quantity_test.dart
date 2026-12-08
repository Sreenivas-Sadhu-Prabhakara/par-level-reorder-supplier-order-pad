import 'package:flutter_test/flutter_test.dart';
import 'package:par_order_pad/domain/money.dart';
import 'package:par_order_pad/domain/quantity.dart';

void main() {
  group('money', () {
    test('formats with Indian and western grouping', () {
      expect(formatMoney(12345600, Currency.inr), '₹1,23,456');
      expect(formatMoney(12345650, Currency.php), '₱123,456.50');
      expect(formatMoney(5, Currency.inr), '₹0.05');
      expect(formatMoney(-2500, Currency.inr), '-₹25');
    });

    test('parses typed prices into minor units', () {
      final cases = <String, int?>{
        '45': 4500,
        '45.5': 4550,
        '45.05': 4505,
        '₹1,200': 120000,
        '₱32.75': 3275,
        'Rs 60': 6000,
        '0': 0,
        '45.555': null,
        '-5': null,
        'abc': null,
        '': null,
        '10000001': null,
      };
      cases.forEach((raw, want) => expect(parseMoney(raw), want, reason: raw));
    });

    test('decimal and input strings round-trip', () {
      expect(minorToDecimal(8325), '83.25');
      expect(minorToDecimal(-5), '-0.05');
      expect(minorToInput(4500), '45');
      expect(parseMoney(minorToInput(4505)), 4505);
    });

    test('line cost rounds half up, in integers', () {
      expect(lineCost(2500, 3330), 8325); // 2.5 kg × ₹33.30
      expect(lineCost(333, 1000), 333); // 0.333 kg × ₹10
      expect(lineCost(1500, 1), 2); // 1.5 paise → 2
      expect(lineCost(1499, 1), 1);
      expect(lineCost(0, 9999), 0);
    });
  });

  group('quantity', () {
    test('parses kitchen quantities exactly', () {
      final cases = <String, int?>{
        '2.5': 2500,
        '0.250': 250,
        '12': 12000,
        '.5': 500,
        '1,000': 1000000,
        '0.0001': null,
        '-1': null,
        '.': null,
        '': null,
        '2 kg': null,
      };
      cases.forEach((raw, want) => expect(parseQty(raw), want, reason: raw));
    });

    test('formats without trailing zeros', () {
      expect(formatQty(2500), '2.5');
      expect(formatQty(250), '0.25');
      expect(formatQty(12000), '12');
      expect(formatQty(1), '0.001');
      expect(formatQtyUnit(5000, 'kg'), '5 kg');
      expect(formatQtyUnit(5000, ' '), '5');
    });

    test('0.3 − 0.1 is exactly 0.2', () {
      expect(parseQty('0.3')! - parseQty('0.1')!, parseQty('0.2'));
    });

    test('rounds up to whole packs', () {
      expect(roundUpToPack(7000, 5000), 10000);
      expect(roundUpToPack(10000, 5000), 10000);
      expect(roundUpToPack(10001, 5000), 15000);
      expect(roundUpToPack(1, 30000), 30000);
      expect(roundUpToPack(3250, 0), 3250);
      expect(roundUpToPack(0, 5000), 0);
      expect(roundUpToPack(-5, 5000), 0);
    });
  });
}
