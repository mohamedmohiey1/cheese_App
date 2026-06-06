// lib/providers/cart_provider.dart
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

class CartItem {
  final String id;
  final String name;
  final double price;
  final String imageUrl;
  double quantity; // ✅ double لدعم الكسور

  CartItem({
    required this.id,
    required this.name,
    required this.price,
    required this.imageUrl,
    this.quantity = 1.0, // ✅ افتراضي 1.0
  });

  CartItem copyWith({
    String? id,
    String? name,
    double? price,
    String? imageUrl,
    double? quantity,
  }) {
    return CartItem(
      id: id ?? this.id,
      name: name ?? this.name,
      price: price ?? this.price,
      imageUrl: imageUrl ?? this.imageUrl,
      quantity: quantity ?? this.quantity,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'price': price,
        'imageUrl': imageUrl,
        'quantity': quantity, // ✅ double
      };

  factory CartItem.fromMap(Map<String, dynamic> map) => CartItem(
        id: map['id'] as String? ?? '',
        name: map['name'] as String? ?? '',
        price: (map['price'] as num?)?.toDouble() ?? 0.0,
        imageUrl: map['imageUrl'] as String? ?? '',
        quantity: (map['quantity'] as num?)?.toDouble() ?? 1.0, // ✅ double
      );

  String toJson() => json.encode(toMap());
  factory CartItem.fromJson(String source) => CartItem.fromMap(json.decode(source));

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CartItem && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}

class CartProvider with ChangeNotifier {
  static const String _prefsKey = 'cart';
  final Map<String, CartItem> _items = {};

  CartProvider() {
    _loadCart();
  }

  // ========== Getters ==========
  Map<String, CartItem> get items => Map.unmodifiable(_items);
  List<CartItem> get itemsList => List.unmodifiable(_items.values);
  
  // ✅ مجموع الكميات (double)
  double get itemCount => _items.values.fold(0.0, (sum, item) => sum + item.quantity);
  
  int get uniqueItemCount => _items.length;
  
  double get totalAmount => _items.values.fold(
        0.0,
        (sum, item) => sum + (item.price * item.quantity),
      );
  
  bool get isEmpty => _items.isEmpty;

  // ========== إدارة التخزين ==========
  Future<void> _loadCart() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonData = prefs.getString(_prefsKey);
      if (jsonData != null) {
        final Map<String, dynamic> data = json.decode(jsonData);
        _items.clear();
        data.forEach((key, value) {
          _items[key] = CartItem.fromMap(value);
        });
        notifyListeners();
      }
    } catch (e) {
      debugPrint('خطأ في تحميل السلة: $e');
    }
  }

  Future<void> _saveCart() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = _items.map((key, value) => MapEntry(key, value.toMap()));
      await prefs.setString(_prefsKey, json.encode(data));
    } catch (e) {
      debugPrint('خطأ في حفظ السلة: $e');
    }
  }

  // ========== عمليات السلة ==========
  void addItem(String productId, String name, double price, String imageUrl) {
    _addItemWithQuantity(productId, name, price, imageUrl, 1.0);
  }

  // ✅ كمية double
  void addItemWithQuantity(
    String productId,
    String name,
    double price,
    String imageUrl,
    double quantity,
  ) {
    if (quantity <= 0) return;
    _addItemWithQuantity(productId, name, price, imageUrl, quantity);
  }

  void _addItemWithQuantity(
    String productId,
    String name,
    double price,
    String imageUrl,
    double quantity,
  ) {
    if (_items.containsKey(productId)) {
      _items.update(
        productId,
        (item) => item.copyWith(quantity: item.quantity + quantity),
      );
    } else {
      _items[productId] = CartItem(
        id: productId,
        name: name,
        price: price,
        imageUrl: imageUrl,
        quantity: quantity,
      );
    }
    _saveCart();
    notifyListeners();
  }

  void removeItem(String productId) {
    if (_items.remove(productId) != null) {
      _saveCart();
      notifyListeners();
    }
  }

  // ✅ زيادة بمقدار 1.0
  void increaseQuantity(String productId) {
    final item = _items[productId];
    if (item != null) {
      _items[productId] = item.copyWith(quantity: item.quantity + 1.0);
      _saveCart();
      notifyListeners();
    }
  }

  // ✅ نقصان بمقدار 1.0
  void decreaseQuantity(String productId) {
    final item = _items[productId];
    if (item != null) {
      if (item.quantity > 1.0) {
        _items[productId] = item.copyWith(quantity: item.quantity - 1.0);
      } else {
        _items.remove(productId);
      }
      _saveCart();
      notifyListeners();
    }
  }

  // ✅ تحديث بكمية double
  void updateQuantity(String productId, double newQuantity) {
    if (newQuantity <= 0) {
      removeItem(productId);
    } else {
      final item = _items[productId];
      if (item != null) {
        _items[productId] = item.copyWith(quantity: newQuantity);
        _saveCart();
        notifyListeners();
      }
    }
  }

  void clearCart() {
    _items.clear();
    _saveCart();
    notifyListeners();
  }

  // ========== استعلامات ==========
  double getItemQuantity(String productId) => _items[productId]?.quantity ?? 0.0;
  bool isInCart(String productId) => _items.containsKey(productId);
  double getItemPrice(String productId) => _items[productId]?.price ?? 0.0;
  
  double getItemSubtotal(String productId) {
    final item = _items[productId];
    return item != null ? item.price * item.quantity : 0.0;
  }

  CartItem? getItem(String productId) => _items[productId];

  List<CartItem> searchCart(String query) {
    if (query.isEmpty) return itemsList;
    return itemsList
        .where((item) => item.name.toLowerCase().contains(query.toLowerCase()))
        .toList();
  }

  void updateItem(
    String productId, {
    String? name,
    double? price,
    String? imageUrl,
  }) {
    final item = _items[productId];
    if (item != null) {
      _items[productId] = item.copyWith(
        name: name,
        price: price,
        imageUrl: imageUrl,
      );
      _saveCart();
      notifyListeners();
    }
  }
}