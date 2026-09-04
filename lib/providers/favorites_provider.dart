import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Local, device-persisted favorites for tuitions.
///
/// Works fully offline (no backend needed): the set of favorited tuition ids
/// is stored in SharedPreferences under [_prefsKey] and survives app restarts.
/// If a backend "wishlist" is added later, sync can be layered on top of this
/// without changing the widget-facing API.
class FavoritesProvider with ChangeNotifier {
  static const String _prefsKey = 'favorite_tuition_ids';

  final Set<int> _ids = {};
  bool _loaded = false;

  bool get isLoaded => _loaded;
  Set<int> get ids => Set.unmodifiable(_ids);
  int get count => _ids.length;

  bool isFavorite(int id) => _ids.contains(id);

  /// Load the saved ids from disk. Safe to call multiple times.
  Future<void> load() async {
    if (_loaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getStringList(_prefsKey) ?? [];
      _ids
        ..clear()
        ..addAll(stored
            .map((s) => int.tryParse(s))
            .whereType<int>());
    } catch (_) {
      // Ignore read errors — start with an empty set.
    }
    _loaded = true;
    notifyListeners();
  }

  /// Toggle favorite state for [id] and persist. Returns the new state
  /// (true = now favorited).
  Future<bool> toggle(int id) async {
    final nowFav = !_ids.contains(id);
    if (nowFav) {
      _ids.add(id);
    } else {
      _ids.remove(id);
    }
    notifyListeners();
    await _persist();
    return nowFav;
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        _prefsKey,
        _ids.map((e) => e.toString()).toList(),
      );
    } catch (_) {
      // Best-effort; in-memory state stays correct even if the write fails.
    }
  }
}
