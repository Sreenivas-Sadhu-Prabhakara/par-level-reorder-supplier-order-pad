import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/money.dart';
import '../domain/quantity.dart';

const TextInputType decimalKeyboard = TextInputType.numberWithOptions(
  decimal: true,
);

/// Digits, one dot and grouping commas only — the parsers do the rest.
final List<TextInputFormatter> numberInput = [
  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
];

void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          child: const Text('Keep'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(c, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return ok ?? false;
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.text, {this.trailing, super.key});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 8, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class EmptyNote extends StatelessWidget {
  const EmptyNote(this.text, {this.action, super.key});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Text(
            text,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    );
  }
}

/// Asks for one quantity. Returns `null` on cancel.
Future<int?> askQuantity(
  BuildContext context, {
  required String title,
  required String unit,
  int? initial,
  String? help,
}) async {
  final controller = TextEditingController(
    text: initial == null ? '' : formatQty(initial),
  );
  final result = await showDialog<int>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setState) {
        final parsed = parseQty(controller.text);
        return AlertDialog(
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: controller,
                autofocus: true,
                keyboardType: decimalKeyboard,
                inputFormatters: numberInput,
                decoration: InputDecoration(
                  labelText: 'Quantity',
                  suffixText: unit,
                  errorText: controller.text.isNotEmpty && parsed == null
                      ? 'Up to 3 decimals'
                      : null,
                ),
                onChanged: (_) => setState(() {}),
              ),
              if (help != null) ...[const SizedBox(height: 8), Text(help)],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: parsed == null ? null : () => Navigator.pop(c, parsed),
              child: const Text('OK'),
            ),
          ],
        );
      },
    ),
  );
  // Not disposed here: the dialog's exit animation still reads it.
  return result;
}

/// `₹56/kg`.
String perUnit(int priceMinor, Currency c, String unit) => unit.isEmpty
    ? formatMoney(priceMinor, c)
    : '${formatMoney(priceMinor, c)}/$unit';
