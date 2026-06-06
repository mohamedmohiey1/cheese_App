// lib/services/admin_service.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AdminService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  
  // التحقق مما إذا كان المستخدم مشرفاً
  bool get isAdmin {
    final user = _auth.currentUser;
    if (user == null) return false;
    
    // يمكنك تعديل هذا المنطق بناءً على كيفية تخزين صلاحيات المستخدم
    // مثلاً: التحقق من حقل isAdmin في Firestore
    return user.email?.contains('admin') == true || 
           user.email == 'admin@example.com' ||
           user.uid == 'admin_uid_here'; // أضف UID الخاص بالمشرف
  }
  
  // الحصول على معلومات المشرف من Firestore
  Future<bool> checkAdminRole() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    
    try {
      final userDoc = await _firestore.collection('users').doc(user.uid).get();
      if (userDoc.exists) {
        final data = userDoc.data();
        return data?['isAdmin'] == true || 
               data?['role'] == 'admin' ||
               user.email?.contains('admin') == true;
      }
      return false;
    } catch (e) {
      print('Error checking admin role: $e');
      return false;
    }
  }

  // الحصول على جميع المستخدمين
  Stream<QuerySnapshot> getAllUsers() {
    return _firestore
        .collection('users')
        .snapshots();
  }

  // الحصول على جميع المنتجات
  Stream<QuerySnapshot> getAllProducts() {
    return _firestore
        .collection('products')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  // الحصول على جميع الطلبات
  Stream<QuerySnapshot> getAllOrders() {
    return _firestore
        .collection('orders')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  // الحصول على الطلبات حسب الحالة
  Stream<QuerySnapshot> getOrdersByStatus(String status) {
    return _firestore
        .collection('orders')
        .where('status', isEqualTo: status)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  // تحديث حالة الطلب
  Future<void> updateOrderStatus(String orderId, String newStatus) async {
    await _firestore.collection('orders').doc(orderId).update({
      'status': newStatus,
      'updatedAt': DateTime.now(),
    });
    
    // إضافة سجل في التاريخ
    await _firestore
        .collection('orders')
        .doc(orderId)
        .collection('statusHistory')
        .add({
          'status': newStatus,
          'updatedAt': DateTime.now(),
          'updatedBy': _auth.currentUser?.uid ?? 'admin',
        });
  }

  // إلغاء الطلب بواسطة المشرف
  Future<void> cancelOrder(String orderId, {String? reason}) async {
    await _firestore.collection('orders').doc(orderId).update({
      'status': 'ملغي',
      'cancelledReason': reason ?? 'تم الإلغاء بواسطة المشرف',
      'cancelledAt': DateTime.now(),
      'updatedAt': DateTime.now(),
      'cancelledBy': _auth.currentUser?.uid ?? 'admin',
    });
  }

  // إضافة منتج جديد
  Future<void> addProduct({
    required String name,
    required String description,
    required double price,
    required String category,
    required int stock,
    required String imageUrl,
    bool isAvailable = true,
    double? discount,
  }) async {
    await _firestore.collection('products').add({
      'name': name,
      'description': description,
      'price': price,
      'category': category,
      'stock': stock,
      'imageUrl': imageUrl,
      'isAvailable': isAvailable,
      'discount': discount ?? 0.0,
      'originalPrice': price,
      'createdAt': DateTime.now(),
      'updatedAt': DateTime.now(),
    });
  }

  // تحديث منتج
  Future<void> updateProduct({
    required String productId,
    required String name,
    required String description,
    required double price,
    required String category,
    required int stock,
    required String imageUrl,
    bool isAvailable = true,
    double? discount,
  }) async {
    await _firestore.collection('products').doc(productId).update({
      'name': name,
      'description': description,
      'price': price,
      'category': category,
      'stock': stock,
      'imageUrl': imageUrl,
      'isAvailable': isAvailable,
      'discount': discount ?? 0.0,
      'updatedAt': DateTime.now(),
    });
  }

  // حذف منتج
  Future<void> deleteProduct(String productId) async {
    await _firestore.collection('products').doc(productId).delete();
  }

  // الحصول على إحصائيات المبيعات
  Future<Map<String, dynamic>> getSalesStats({DateTime? startDate, DateTime? endDate}) async {
    Query query = _firestore
        .collection('orders')
        .where('status', whereIn: ['مكتمل', 'تم التسليم']);
    
    // تطبيق الفلترة حسب التاريخ إذا تم توفيره
    if (startDate != null && endDate != null) {
      query = query
          .where('createdAt', isGreaterThanOrEqualTo: startDate)
          .where('createdAt', isLessThanOrEqualTo: endDate);
    }
    
    final ordersSnapshot = await query.get();
    
    double totalRevenue = 0;
    int totalOrders = ordersSnapshot.docs.length;
    int totalItemsSold = 0;
    
    for (final doc in ordersSnapshot.docs) {
      final data = doc.data() as Map<String, dynamic>;
      totalRevenue += (data['total'] as num?)?.toDouble() ?? 0;
      
      final items = data['items'] as List<dynamic>? ?? [];
      for (final item in items) {
        totalItemsSold += (item['quantity'] as num?)?.toInt() ?? 0;
      }
    }
    
    return {
      'totalRevenue': totalRevenue,
      'totalOrders': totalOrders,
      'totalItemsSold': totalItemsSold,
      'averageOrderValue': totalOrders > 0 ? totalRevenue / totalOrders : 0,
    };
  }

  // الحصول على عدد المستخدمين المسجلين
  Future<int> getUserCount() async {
    final usersSnapshot = await _firestore.collection('users').get();
    return usersSnapshot.docs.length;
  }

  // الحصول على المنتجات الأكثر مبيعاً
  Future<List<Map<String, dynamic>>> getTopSellingProducts({int limit = 10}) async {
    final ordersSnapshot = await _firestore
        .collection('orders')
        .where('status', whereIn: ['مكتمل', 'تم التسليم'])
        .get();
    
    final Map<String, Map<String, dynamic>> productSales = {};
    
    for (final doc in ordersSnapshot.docs) {
      final data = doc.data() as Map<String, dynamic>;
      final items = data['items'] as List<dynamic>? ?? [];
      
      for (final item in items) {
        final productId = item['productId'] as String?;
        final name = item['name'] as String? ?? 'منتج';
        final quantity = (item['quantity'] as num?)?.toInt() ?? 0;
        final price = (item['price'] as num?)?.toDouble() ?? 0;
        
        if (productId != null) {
          if (productSales.containsKey(productId)) {
            productSales[productId]!['quantity'] = (productSales[productId]!['quantity'] as int) + quantity;
            productSales[productId]!['revenue'] = (productSales[productId]!['revenue'] as double) + (quantity * price);
          } else {
            productSales[productId] = {
              'name': name,
              'quantity': quantity,
              'revenue': quantity * price,
              'productId': productId,
              'imageUrl': item['imageUrl'] as String? ?? '',
            };
          }
        }
      }
    }
    
    final List<Map<String, dynamic>> sortedList = productSales.values.toList();
    
    // التصحيح: تحديد الأنواع بشكل صريح للمقارنة
    sortedList.sort((a, b) {
      final quantityA = a['quantity'] as int;
      final quantityB = b['quantity'] as int;
      return quantityB.compareTo(quantityA); // ترتيب تنازلي
    });
    
    return sortedList.take(limit).toList();
  }

  // تحديث حالة توفر المنتج
  Future<void> toggleProductAvailability(String productId, bool isAvailable) async {
    await _firestore.collection('products').doc(productId).update({
      'isAvailable': isAvailable,
      'updatedAt': DateTime.now(),
    });
  }

  // الحصول على طلب محدد
  Future<DocumentSnapshot> getOrderById(String orderId) async {
    return await _firestore.collection('orders').doc(orderId).get();
  }

  // تحديث مخزون المنتج
  Future<void> updateProductStock(String productId, int newStock) async {
    await _firestore.collection('products').doc(productId).update({
      'stock': newStock,
      'updatedAt': DateTime.now(),
    });
  }

  // تحديث معلومات المستخدم
  Future<void> updateUserRole(String userId, String role) async {
    await _firestore.collection('users').doc(userId).update({
      'role': role,
      'updatedAt': DateTime.now(),
    });
  }

  // حذف مستخدم
  Future<void> deleteUser(String userId) async {
    await _firestore.collection('users').doc(userId).delete();
  }

  // إنشاء إشعار لجميع المستخدمين
  Future<void> sendNotificationToAllUsers({
    required String title,
    required String message,
    String? type,
  }) async {
    final usersSnapshot = await _firestore.collection('users').get();
    final batch = _firestore.batch();
    
    for (final userDoc in usersSnapshot.docs) {
      final notificationRef = _firestore
          .collection('users')
          .doc(userDoc.id)
          .collection('notifications')
          .doc();
      
      batch.set(notificationRef, {
        'title': title,
        'message': message,
        'type': type ?? 'عام',
        'read': false,
        'createdAt': DateTime.now(),
      });
    }
    
    await batch.commit();
  }

  // الحصول على إشعارات مستخدم معين
  Stream<QuerySnapshot> getUserNotifications(String userId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('notifications')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  // تحديث حالة قراءة الإشعار
  Future<void> markNotificationAsRead(String userId, String notificationId) async {
    await _firestore
        .collection('users')
        .doc(userId)
        .collection('notifications')
        .doc(notificationId)
        .update({
          'read': true,
          'readAt': DateTime.now(),
        });
  }

  // الحصول على إحصائيات اليوم
  Future<Map<String, dynamic>> getTodayStats() async {
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day);
    final endOfDay = startOfDay.add(Duration(days: 1));
    
    final ordersQuery = await _firestore
        .collection('orders')
        .where('createdAt', isGreaterThanOrEqualTo: startOfDay)
        .where('createdAt', isLessThan: endOfDay)
        .get();
    
    double todayRevenue = 0;
    int todayOrders = ordersQuery.docs.length;
    int todayPendingOrders = 0;
    
    for (final doc in ordersQuery.docs) {
      final data = doc.data() as Map<String, dynamic>;
      if (data['status'] == 'مكتمل' || data['status'] == 'تم التسليم') {
        todayRevenue += (data['total'] as num?)?.toDouble() ?? 0;
      }
      if (data['status'] == 'جديد' || data['status'] == 'قيد التجهيز') {
        todayPendingOrders++;
      }
    }
    
    return {
      'todayRevenue': todayRevenue,
      'todayOrders': todayOrders,
      'todayPendingOrders': todayPendingOrders,
    };
  }

  // الحصول على طلبات اليوم
  Stream<QuerySnapshot> getTodayOrders() {
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day);
    final endOfDay = startOfDay.add(Duration(days: 1));
    
    return _firestore
        .collection('orders')
        .where('createdAt', isGreaterThanOrEqualTo: startOfDay)
        .where('createdAt', isLessThan: endOfDay)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  // البحث في الطلبات
  Stream<QuerySnapshot> searchOrders(String query) {
    return _firestore
        .collection('orders')
        .where('orderNumber', isGreaterThanOrEqualTo: query)
        .where('orderNumber', isLessThan: query + 'z')
        .orderBy('orderNumber')
        .limit(20)
        .snapshots();
  }

  // البحث في المنتجات
  Stream<QuerySnapshot> searchProducts(String query) {
    return _firestore
        .collection('products')
        .where('name', isGreaterThanOrEqualTo: query)
        .where('name', isLessThan: query + 'z')
        .orderBy('name')
        .limit(20)
        .snapshots();
  }

  // البحث في المستخدمين
  Stream<QuerySnapshot> searchUsers(String query) {
    return _firestore
        .collection('users')
        .where('name', isGreaterThanOrEqualTo: query)
        .where('name', isLessThan: query + 'z')
        .orderBy('name')
        .limit(20)
        .snapshots();
  }

  // إضافة كود خصم
  Future<void> addDiscountCode({
    required String code,
    required double discountPercentage,
    required int maxUses,
    required DateTime expiryDate,
    double? minOrderValue,
  }) async {
    await _firestore.collection('discountCodes').doc(code).set({
      'code': code,
      'discountPercentage': discountPercentage,
      'maxUses': maxUses,
      'currentUses': 0,
      'expiryDate': expiryDate,
      'minOrderValue': minOrderValue ?? 0,
      'isActive': true,
      'createdAt': DateTime.now(),
    });
  }

  // تحديث ترتيب المنتجات
  Future<void> updateProductOrder(List<String> productIds) async {
    final batch = _firestore.batch();
    
    for (int i = 0; i < productIds.length; i++) {
      final productRef = _firestore.collection('products').doc(productIds[i]);
      batch.update(productRef, {
        'orderIndex': i,
        'updatedAt': DateTime.now(),
      });
    }
    
    await batch.commit();
  }

  // تصدير البيانات إلى CSV
  Future<List<Map<String, dynamic>>> exportOrdersToCSV() async {
    final ordersSnapshot = await _firestore
        .collection('orders')
        .orderBy('createdAt', descending: true)
        .get();
    
    final List<Map<String, dynamic>> ordersData = [];
    
    for (final doc in ordersSnapshot.docs) {
      final data = doc.data() as Map<String, dynamic>;
      ordersData.add({
        'orderId': doc.id,
        'userName': data['userName'] ?? '',
        'userEmail': data['userEmail'] ?? '',
        'total': data['total'] ?? 0,
        'status': data['status'] ?? '',
        'createdAt': (data['createdAt'] as Timestamp?)?.toDate().toString() ?? '',
        'address': data['address'] ?? '',
        'paymentMethod': data['paymentMethod'] ?? '',
      });
    }
    
    return ordersData;
  }

  // حذف جميع البيانات (للتطوير فقط)
  Future<void> deleteAllTestData() async {
    // تحذير: هذه الدالة لحذف البيانات التجريبية فقط
    final collections = ['test_orders', 'test_products', 'test_users'];
    
    for (final collection in collections) {
      final snapshot = await _firestore.collection(collection).get();
      final batch = _firestore.batch();
      
      for (final doc in snapshot.docs) {
        batch.delete(doc.reference);
      }
      
      await batch.commit();
    }
  }
}