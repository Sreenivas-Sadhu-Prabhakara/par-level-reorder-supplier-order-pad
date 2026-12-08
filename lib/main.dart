import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'data/book_repository.dart';
import 'data/book_store.dart';
import 'ui/app_scope.dart';
import 'ui/home_screen.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // A phone that will not give the app storage still gets tonight's order
  // out; the home screen says nothing will be kept.
  BookRepository repository;
  try {
    repository = BookRepository(await SharedPreferences.getInstance());
  } on Exception {
    repository = BookRepository.unavailable();
  }

  runApp(OrderPadApp(store: BookStore(repository)));
}

/// Hands a wa.me or sms: link to the phone's own app.
Future<bool> openExternally(Uri uri) async {
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } on Exception {
    return false;
  }
}

class OrderPadApp extends StatelessWidget {
  const OrderPadApp({
    required this.store,
    this.openUri = openExternally,
    super.key,
  });

  final BookStore store;
  final OpenUri openUri;

  @override
  Widget build(BuildContext context) {
    return BookScope(
      notifier: store,
      openUri: openUri,
      child: MaterialApp(
        title: 'Order Pad',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        home: const HomeScreen(),
      ),
    );
  }
}
