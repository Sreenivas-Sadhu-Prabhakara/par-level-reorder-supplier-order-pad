import 'package:flutter/widgets.dart';

import '../data/book_store.dart';

/// Opens a link in another app. Returns false if nothing could open it.
typedef OpenUri = Future<bool> Function(Uri uri);

/// Hands the book down the tree and rebuilds the screens when it changes.
/// One [InheritedNotifier] instead of a state-management package: the app has
/// one piece of shared state.
class BookScope extends InheritedNotifier<BookStore> {
  const BookScope({
    required BookStore super.notifier,
    required this.openUri,
    required super.child,
    super.key,
  });

  /// Injected so tests can see what would have been opened.
  final OpenUri openUri;

  static BookStore of(BuildContext context) {
    final store = context
        .dependOnInheritedWidgetOfExactType<BookScope>()
        ?.notifier;
    assert(store != null, 'No BookScope above this widget');
    return store!;
  }

  /// For callbacks that act but need not rebuild.
  static BookStore read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<BookScope>()!.notifier!;

  static OpenUri opener(BuildContext context) =>
      context.getInheritedWidgetOfExactType<BookScope>()!.openUri;
}
