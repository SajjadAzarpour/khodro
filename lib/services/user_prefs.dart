import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Persistence for the small per-user state — favorites and recently viewed —
/// through the host's `khodro/prefs` channel.
///
/// This mirrors the `khodro/links` decision (see MainActivity.kt): the
/// `shared_preferences` plugin pins an AGP version this offline build
/// environment cannot resolve, and five key/value strings do not justify
/// growing the Gradle dependency graph. On hosts without the channel (tests,
/// desktop) the store degrades to in-memory, which keeps every caller working
/// — the data simply does not survive a restart there.
class UserPrefs extends ChangeNotifier {
  UserPrefs._();

  /// Additional instances for tests, over an injected store.
  @visibleForTesting
  UserPrefs.forTesting({PrefsStore? store}) {
    this.store = store ?? InMemoryPrefsStore();
  }

  static final UserPrefs instance = UserPrefs._();

  /// Injectable store; tests swap this instead of the channel.
  PrefsStore store = MethodPrefsStore();

  static const int maxRecent = 5;

  static const String _favoritesKey = 'favorites';
  static const String _recentKey = 'recent_cars';

  Set<String> _favorites = <String>{};
  List<String> _recent = <String>[];
  bool _loaded = false;

  Set<String> get favorites => Set.unmodifiable(_favorites);
  List<String> get recent => List.unmodifiable(_recent);
  bool get isFavorite => _loaded && _favorites.isNotEmpty;

  /// Whether the initial load has finished. The UI shows the strip/chip only
  /// after this, so nothing flashes empty while the channel round-trips.
  bool get loaded => _loaded;

  Future<void> load() async {
    try {
      final favorites = await store.getStringList(_favoritesKey);
      final recent = await store.getStringList(_recentKey);
      _favorites = {...?favorites};
      _recent = [...?recent];
    } catch (_) {
      // Unreadable store: start empty rather than crash the home screen.
    }
    _loaded = true;
    notifyListeners();
  }

  bool isFavoriteCar(String carId) => _favorites.contains(carId);

  Future<void> toggleFavorite(String carId) async {
    if (!_favorites.remove(carId)) _favorites.add(carId);
    notifyListeners();
    try {
      await store.setStringList(_favoritesKey, _favorites.toList());
    } catch (_) {
      // In-memory state is already correct; persistence can retry later.
    }
  }

  /// Moves [carId] to the front of the recency list, capped at [maxRecent].
  Future<void> recordView(String carId) async {
    _recent
      ..remove(carId)
      ..insert(0, carId);
    if (_recent.length > maxRecent) _recent.length = maxRecent;
    notifyListeners();
    try {
      await store.setStringList(_recentKey, _recent);
    } catch (_) {
      // Same as favorites: keep the session state, skip the write.
    }
  }

  /// Test seam: resets the singleton's state between tests.
  @visibleForTesting
  void resetForTesting({PrefsStore? store}) {
    this.store = store ?? InMemoryPrefsStore();
    _favorites = <String>{};
    _recent = <String>[];
    _loaded = false;
  }
}

/// The three operations prefs persistence actually needs.
abstract class PrefsStore {
  Future<List<String>?> getStringList(String key);
  Future<void> setStringList(String key, List<String> value);

  /// Single-string slot (the premium grant cache uses it).
  Future<String?> getString(String key);
  Future<void> setString(String key, String value);
}

/// Real store: the Android host's SharedPreferences via `khodro/prefs`.
class MethodPrefsStore implements PrefsStore {
  static const MethodChannel _channel = MethodChannel('khodro/prefs');

  @override
  Future<List<String>?> getStringList(String key) async {
    final value = await _channel.invokeMethod<List?>('getStringList', {
      'key': key,
    });
    return value?.map((e) => e.toString()).toList();
  }

  @override
  Future<void> setStringList(String key, List<String> value) =>
      _channel.invokeMethod('setStringList', {'key': key, 'value': value});

  @override
  Future<String?> getString(String key) async {
    try {
      return await _channel.invokeMethod<String>('getString', {'key': key});
    } on MissingPluginException {
      // Hosts older than the premium feature did not answer these methods.
      return null;
    }
  }

  @override
  Future<void> setString(String key, String value) =>
      _channel.invokeMethod('setString', {'key': key, 'value': value});
}

/// Fallback for hosts without the channel (tests, desktop): session-only.
class InMemoryPrefsStore implements PrefsStore {
  final Map<String, Object> _data = {};

  @override
  Future<List<String>?> getStringList(String key) async {
    final value = _data[key];
    return value is List<String> ? value : null;
  }

  @override
  Future<void> setStringList(String key, List<String> value) async {
    _data[key] = List.of(value);
  }

  @override
  Future<String?> getString(String key) async => _data[key] as String?;

  @override
  Future<void> setString(String key, String value) async {
    _data[key] = value;
  }
}
