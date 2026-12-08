import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/book.dart';

/// Reads and writes the whole order book to the phone's own storage: one JSON
/// document under one key. There is no server and no sync; nothing in this
/// class opens a socket.
class BookRepository {
  BookRepository(SharedPreferences prefs) : _prefs = prefs;

  /// For a phone that will not hand over storage. The app still works for
  /// tonight's order; it just cannot keep anything, and says so.
  BookRepository.unavailable() : _prefs = null;

  /// Versioned, so a future format change can migrate instead of guessing.
  static const String storageKey = 'par_order_pad.book.v1';

  final SharedPreferences? _prefs;

  bool get isPersistent => _prefs != null;

  /// A missing or damaged document opens as an empty book. A damaged one is
  /// also kept under a side key, so it is never overwritten and lost.
  Book load() {
    final prefs = _prefs;
    final raw = prefs?.getString(storageKey);
    if (raw == null || raw.isEmpty) return Book.empty;
    try {
      return Book.fromJson(jsonDecode(raw));
    } on FormatException {
      prefs!.setString('$storageKey.damaged', raw);
      return Book.empty;
    }
  }

  /// Returns false if the platform refused to store it.
  Future<bool> save(Book book) async {
    final prefs = _prefs;
    if (prefs == null) return false;
    try {
      return await prefs.setString(storageKey, jsonEncode(book.toJson()));
    } on Exception {
      return false;
    }
  }

  Future<bool> clear() async => await _prefs?.remove(storageKey) ?? true;
}
