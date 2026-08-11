import 'package:flutter/material.dart';
import 'settings_saver.dart';

class FavoritesNotifier extends ChangeNotifier {
  static final FavoritesNotifier instance = FavoritesNotifier();
  Set<int> _favorites = {};
  Set<int> get favorites => _favorites;
  bool isFavorite(int hash) => _favorites.contains(hash);

  void toggleFavorite(int hash) {
    if (_favorites.contains(hash)) {
      _favorites.remove(hash);
    } else {
      _favorites.add(hash);
    }
    notifyListeners();
    SettingsSaver.saveAll();
  }

  void setFavorites(Set<int> newFavorites) {
    _favorites = newFavorites;
    notifyListeners();
  }

  void clearFavorites() {
    _favorites.clear();
    notifyListeners();
    SettingsSaver.saveAll();
  }
}