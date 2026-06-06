// lib/providers/favorites.dart
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

class FavoriteItem {
  final String id;
  final String name;
  final String imageUrl;
  final double price;
  final String category;

  FavoriteItem({
    required this.id,
    required this.name,
    required this.imageUrl,
    required this.price,
    required this.category,
  });

  // تحويل الكائن إلى Map لحفظه في SharedPreferences
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'imageUrl': imageUrl,
      'price': price,
      'category': category,
    };
  }

  // إنشاء كائن من Map
  factory FavoriteItem.fromMap(Map<String, dynamic> map) {
    return FavoriteItem(
      id: map['id'] ?? '',
      name: map['name'] ?? '',
      imageUrl: map['imageUrl'] ?? '',
      price: (map['price'] as num).toDouble(),
      category: map['category'] ?? '',
    );
  }

  // تحويل إلى JSON
  String toJson() => json.encode(toMap());
  
  // إنشاء من JSON
  factory FavoriteItem.fromJson(String source) => 
      FavoriteItem.fromMap(json.decode(source));
}

class FavoritesProvider with ChangeNotifier {
  List<FavoriteItem> _favorites = [];
  static const String _prefsKey = 'favorites';

  FavoritesProvider() {
    _loadFavorites();
  }

  List<FavoriteItem> get favorites => [..._favorites];

  // عدد المنتجات المفضلة
  int get favoritesCount => _favorites.length;

  // تحميل المفضلة من SharedPreferences
  Future<void> _loadFavorites() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonData = prefs.getString(_prefsKey);
      
      if (jsonData != null) {
        final List<dynamic> jsonList = json.decode(jsonData);
        _favorites = jsonList
            .map((item) => FavoriteItem.fromMap(item as Map<String, dynamic>))
            .toList();
        notifyListeners();
      }
    } catch (e) {
      print('Error loading favorites: $e');
    }
  }

  // حفظ المفضلة إلى SharedPreferences
  Future<void> _saveFavorites() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonList = _favorites.map((item) => item.toMap()).toList();
      final jsonData = json.encode(jsonList);
      await prefs.setString(_prefsKey, jsonData);
    } catch (e) {
      print('Error saving favorites: $e');
    }
  }

  // إضافة منتج للمفضلة
  void addFavorite(String id, String name, String imageUrl, double price, String category) {
    if (!isFavorite(id)) {
      _favorites.add(FavoriteItem(
        id: id,
        name: name,
        imageUrl: imageUrl,
        price: price,
        category: category,
      ));
      _saveFavorites();
      notifyListeners();
    }
  }

  // إزالة منتج من المفضلة
  void removeFavorite(String id) {
    _favorites.removeWhere((item) => item.id == id);
    _saveFavorites();
    notifyListeners();
  }

  // التبديل بين الإضافة والإزالة
  void toggleFavorite(String id, String name, String imageUrl, double price, String category) {
    if (isFavorite(id)) {
      removeFavorite(id);
    } else {
      addFavorite(id, name, imageUrl, price, category);
    }
  }

  // التحقق إذا كان المنتج مفضلاً
  bool isFavorite(String id) {
    return _favorites.any((item) => item.id == id);
  }

  // حذف كل المفضلة
  void clearFavorites() {
    _favorites.clear();
    _saveFavorites();
    notifyListeners();
  }

  // البحث في المفضلة
  List<FavoriteItem> searchFavorites(String query) {
    if (query.isEmpty) return _favorites;
    return _favorites
        .where((item) =>
            item.name.toLowerCase().contains(query.toLowerCase()) ||
            item.category.toLowerCase().contains(query.toLowerCase()))
        .toList();
  }

  // الحصول على منتج معين
  FavoriteItem? getFavorite(String id) {
    try {
      return _favorites.firstWhere((item) => item.id == id);
    } catch (e) {
      return null;
    }
  }

  // تحديث منتج مفضل
  void updateFavorite(String id, String name, String imageUrl, double price, String category) {
    final index = _favorites.indexWhere((item) => item.id == id);
    if (index != -1) {
      _favorites[index] = FavoriteItem(
        id: id,
        name: name,
        imageUrl: imageUrl,
        price: price,
        category: category,
      );
      _saveFavorites();
      notifyListeners();
    }
  }
}