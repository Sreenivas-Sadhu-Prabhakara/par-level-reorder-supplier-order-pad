import 'package:flutter/material.dart';

import 'app_scope.dart';
import 'count_tab.dart';
import 'log_tab.dart';
import 'order_tab.dart';
import 'setup_tab.dart';

/// Four tabs in the order of the nightly routine: count the shelves, send
/// the orders, receive and price the deliveries, and — once — set up.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    // A brand-new book starts on Setup: there is nothing to count yet.
    if (BookScope.read(context).book.items.isEmpty) _tab = 3;
  }

  void _goTo(int tab) => setState(() => _tab = tab);

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final plan = store.plan;
    final lines = plan.groups.fold(0, (n, g) => n + g.lines.length);
    final open = store.book.orders.where((o) => o.isOpen).length;
    const titles = ['Count', 'Order', 'Log', 'Setup'];

    return Scaffold(
      appBar: AppBar(
        title: Text(
          store.book.shopName.isEmpty
              ? titles[_tab]
              : '${titles[_tab]} · ${store.book.shopName}',
        ),
      ),
      body: Column(
        children: [
          if (!store.isPersistent || store.saveError != null)
            MaterialBanner(
              content: Text(
                store.saveError ??
                    'This phone gave the app no storage: nothing will be kept '
                        'after it closes.',
              ),
              actions: const [SizedBox.shrink()],
            ),
          Expanded(
            child: switch (_tab) {
              0 => CountTab(onDone: () => _goTo(1)),
              1 => OrderTab(onSetup: () => _goTo(3)),
              2 => const LogTab(),
              _ => const SetupTab(),
            },
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: _goTo,
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.checklist),
            label: 'Count',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: lines > 0,
              label: Text('$lines'),
              child: const Icon(Icons.shopping_cart_outlined),
            ),
            label: 'Order',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: open > 0,
              label: Text('$open'),
              child: const Icon(Icons.receipt_long_outlined),
            ),
            label: 'Log',
          ),
          const NavigationDestination(icon: Icon(Icons.tune), label: 'Setup'),
        ],
      ),
    );
  }
}
