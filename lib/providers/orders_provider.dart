// lib/providers/orders_provider.dart
import 'package:flutter/foundation.dart';

class OrderItem {
  final String id;
  final String customerName;
  final double total;
  final DateTime date;
  final List<Map<String, dynamic>> items;
  final bool isDeleted;
  final String? deleteReason;

  OrderItem({
    required this.id,
    required this.customerName,
    required this.total,
    required this.date,
    required this.items,
    this.isDeleted = false,
    this.deleteReason,
  });
}

class OrdersProvider with ChangeNotifier {
  List<OrderItem> _orders = [
    OrderItem(
      id: '#AOBVm4A8',
      customerName: 'ycyzfyjvxr',
      total: 300.00,
      date: DateTime(2026, 1, 25, 21, 47),
      items: [
        {'name': 'جاموسي كامل الدسم', 'price': 100.0, 'qty': 1},
        {'name': 'جينة رومي', 'price': 100.0, 'qty': 1},
        {'name': 'زيد بلدي', 'price': 100.0, 'qty': 1},
      ],
      isDeleted: true,
      deleteReason: 'حذف من قبل المشرف',
    ),
  ];

  List<OrderItem> get allOrders => _orders;
  
  List<OrderItem> get activeOrders => 
      _orders.where((order) => !order.isDeleted).toList();
  
  List<OrderItem> get deletedOrders => 
      _orders.where((order) => order.isDeleted).toList();

  void deleteOrder(String orderId, String reason) {
    final index = _orders.indexWhere((order) => order.id == orderId);
    if (index != -1) {
      _orders[index] = OrderItem(
        id: _orders[index].id,
        customerName: _orders[index].customerName,
        total: _orders[index].total,
        date: _orders[index].date,
        items: _orders[index].items,
        isDeleted: true,
        deleteReason: reason,
      );
      notifyListeners();
    }
  }

  void permanentlyDeleteOrder(String orderId) {
    _orders.removeWhere((order) => order.id == orderId);
    notifyListeners();
  }
}