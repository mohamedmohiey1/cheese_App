import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

Future<String> createOrder({
  required List<Map<String, dynamic>> cartItems,
  required String city,
  required String area,
  required String address,
  String notes = '',
}) async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) throw Exception('يجب تسجيل الدخول أولاً');

  try {
    // ✅ 1. قراءة بيانات المستخدم
    final userDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();
    
    String userName = 'مستخدم';
    String userPhone = '';
    String userEmail = user.email ?? '';

    if (userDoc.exists) {
      final userData = userDoc.data() as Map<String, dynamic>;
      userName = userData['name']?.toString() ?? 'مستخدم';
      userPhone = userData['phone']?.toString() ?? '';
    }

    // ✅ 2. حساب الإجمالي
    double total = 0;
    for (var item in cartItems) {
      total += (item['price'] as num).toDouble() * (item['quantity'] as num).toDouble();
    }

    // ✅ 3. إنشاء بيانات الطلب
    final orderData = {
      /// ✅ الحقول المطلوبة حسب قواعد الأمان
      'userid': user.uid, // ⚠️ مهم: بالحروف الصغيرة حسب القواعد
      'status': 'جديد', // ⚠️ مهم: يجب أن تكون 'جديد' وليس 'pending'
      'adminConfirmed': false, // ⚠️ مهم: يجب أن تكون false عند الإنشاء
      'total': total,
      
      /// بيانات العنوان
      'city': city,
      'area': area,
      'address': address,
      'notes': notes,

      /// بيانات المستخدم
      'userName': userName,
      'userPhone': userPhone,
      'userEmail': userEmail,

      /// عناصر الطلب
      'items': cartItems.map((item) {
        return {
          'id': item['id'],
          'name': item['name'],
          'imageUrl': item['imageUrl'] ?? '',
          'price': item['price'],
          'quantity': item['quantity'],
        };
      }).toList(),

      /// حالة التتبع
      'tracking': 'قيد المعالجة',
      'canCancel': true,

      /// ✅ التاريخ (مهم للقواعد)
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    // ✅ 4. إنشاء الطلب
    final orderRef = await FirebaseFirestore.instance
        .collection('orders')
        .add(orderData);
    
    final orderId = orderRef.id;
    
    print('✅ تم إنشاء طلب جديد: $orderId');

    // ✅ 5. إنشاء إشعار للمشرف
    await _createAdminNotificationForNewOrder(
      orderId: orderId,
      orderData: orderData,
      userId: user.uid,
      userName: userName,
      userPhone: userPhone,
    );

    // ✅ 6. تنظيف السلة بعد إنشاء الطلب بنجاح
    await _clearUserCart(user.uid);

    return orderId; // ✅ إرجاع معرف الطلب

  } catch (error) {
    print('❌ خطأ في إنشاء الطلب: $error');
    throw Exception('فشل في إنشاء الطلب: $error');
  }
}

// ✅ دالة لإنشاء إشعار للمشرف
Future<void> _createAdminNotificationForNewOrder({
  required String orderId,
  required Map<String, dynamic> orderData,
  required String userId,
  required String userName,
  required String userPhone,
}) async {
  try {
    final total = (orderData['total'] ?? 0).toDouble();
    final items = orderData['items'] as List<dynamic>? ?? [];
    final itemsCount = items.length;

    await FirebaseFirestore.instance.collection('admin_notifications').add({
      'type': 'new_order',
      'orderId': orderId,
      'userId': userId,
      'userName': userName,
      'userPhone': userPhone,
      'message': 'طلب جديد من $userName',
      'details': 'تم تقديم طلب جديد برقم #${orderId.substring(0, 8)}\n'
                 'المبلغ: ${total.toStringAsFixed(2)} ج.م\n'
                 'عدد المنتجات: $itemsCount\n'
                 'العنوان: ${orderData['address']}',
      'read': false,
      'createdAt': FieldValue.serverTimestamp(),
      'timestamp': DateTime.now().millisecondsSinceEpoch,
      'priority': 'high',
    });

    print('📢 تم إنشاء إشعار للمشرف للطلب: $orderId');
  } catch (e) {
    print('⚠️ خطأ في إنشاء إشعار للمشرف: $e');
    // لا نرمي الخطأ هنا حتى لا نوقف عملية إنشاء الطلب
  }
}

// ✅ دالة لتنظيف سلة المستخدم بعد إنشاء الطلب
Future<void> _clearUserCart(String userId) async {
  try {
    await FirebaseFirestore.instance
        .collection('carts')
        .doc(userId)
        .delete();
    
    print('✅ تم تنظيف سلة المشتريات للمستخدم: $userId');
  } catch (e) {
    print('⚠️ خطأ في تنظيف السلة: $e');
    // لا نرمي الخطأ هنا
  }
}