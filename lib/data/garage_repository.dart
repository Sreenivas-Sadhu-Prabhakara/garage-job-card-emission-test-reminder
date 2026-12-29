import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/garage.dart';

/// What a load produced: the book, and whether the stored document was present
/// but unreadable.
class LoadResult {
  const LoadResult(this.garage, {required this.corrupt});
  final Garage garage;

  /// True when there was a stored document but it could not be parsed. The app
  /// then shows a loud banner and does not write over it until the user
  /// chooses to start fresh (trap #23 — a damaged file must not open as empty).
  final bool corrupt;
}

/// The slice of a repository the store needs. Declared as an interface so
/// tests can supply an in-memory double without the storage plugin.
abstract class GarageRepositoryLike {
  LoadResult load();
  Future<bool> save(Garage garage);
  Future<bool> clear();
}

/// Reads and writes the whole book to the device's own storage.
///
/// One JSON document under one versioned key. There is no server and no sync;
/// nothing in this class opens a socket.
class GarageRepository implements GarageRepositoryLike {
  GarageRepository(SharedPreferences prefs) : _prefs = prefs;

  /// For a device that will not hand over its storage at all. The app still
  /// runs; it just cannot keep anything, and says so.
  GarageRepository.unavailable() : _prefs = null;

  static const String storageKey = 'garage_jobcard.book.v1';

  final SharedPreferences? _prefs;

  bool get isPersistent => _prefs != null;

  /// Opens the stored book. A missing or empty document is a fresh, empty book.
  /// A document that is present but not valid JSON comes back marked corrupt,
  /// so the caller can refuse it rather than silently showing nothing.
  @override
  LoadResult load() {
    final raw = _prefs?.getString(storageKey);
    if (raw == null || raw.isEmpty) {
      return const LoadResult(Garage.empty, corrupt: false);
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const LoadResult(Garage.empty, corrupt: true);
      return LoadResult(Garage.fromJson(decoded), corrupt: false);
    } on FormatException {
      return const LoadResult(Garage.empty, corrupt: true);
    }
  }

  /// Writes the book. Returns false if the platform refused to store it.
  @override
  Future<bool> save(Garage garage) async {
    final prefs = _prefs;
    if (prefs == null) return false;
    return prefs.setString(storageKey, jsonEncode(garage.toJson()));
  }

  /// Forgets everything stored under the key.
  @override
  Future<bool> clear() async => await _prefs?.remove(storageKey) ?? true;
}
