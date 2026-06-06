// lib/screens/admin_orders_screen.dart
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../services/auth_service.dart';

class AdminOrdersScreen extends StatefulWidget {
  const AdminOrdersScreen({Key? key}) : super(key: key);

  @override
  State<AdminOrdersScreen> createState() => _AdminOrdersScreenState();
}

class _AdminOrdersScreenState extends State<AdminOrdersScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  bool _isLoading = false;
  String? _errorMessage;
  bool _indexError = false;

  // إحصائيات الطلبات العامة
  int _totalOrders = 0;
  int _deliveredOrders = 0;
  int _cancelledOrders = 0;
  int _pendingOrders = 0;

  @override
  void initState() {
    super.initState();
    _refreshCurrentUserData();
    _loadStatistics();
  }

  Future<void> _refreshCurrentUserData() async {
    final auth = Provider.of<AuthService>(context, listen: false);
    await auth.refreshUserData();
  }

  Future<void> _loadStatistics() async {
    try {
      setState(() => _isLoading = true);
      final ordersSnapshot = await _firestore.collection('orders').get();

      _totalOrders = ordersSnapshot.docs.length;
      _deliveredOrders = ordersSnapshot.docs.where((doc) {
        final data = doc.data() as Map<String, dynamic>;
        final status = data['status']?.toString().toLowerCase() ?? '';
        return status.contains('تم التسليم') ||
            status.contains('delivered') ||
            status.contains('مكتمل') ||
            status.contains('completed');
      }).length;

      _cancelledOrders = ordersSnapshot.docs.where((doc) {
        final data = doc.data() as Map<String, dynamic>;
        final status = data['status']?.toString().toLowerCase() ?? '';
        return status.contains('ملغي') || status.contains('cancelled');
      }).length;

      _pendingOrders = ordersSnapshot.docs.where((doc) {
        final data = doc.data() as Map<String, dynamic>;
        final status = data['status']?.toString().toLowerCase() ?? '';
        return status == 'جديد' || status == 'new' ||
            status == 'معلق' || status == 'قيد التجهيز' ||
            status.contains('preparing') || status.contains('في الطريق') ||
            status.contains('on the way');
      }).length;
    } catch (error) {
      print('❌ خطأ في تحميل الإحصائيات: $error');
      _errorMessage = 'خطأ في تحميل الإحصائيات';
    } finally {
      setState(() => _isLoading = false);
    }
  }

  String _formatDate(dynamic date) {
    if (date == null) return 'بدون تاريخ';
    try {
      if (date is Timestamp) {
        return DateFormat('yyyy-MM-dd HH:mm').format(date.toDate());
      }
      return date.toString();
    } catch (e) {
      return 'تاريخ غير صالح';
    }
  }

  Color _getStatusColor(String status) {
    final lowerStatus = status.toLowerCase();
    if (lowerStatus == 'جديد' || lowerStatus == 'new') return const Color(0xFFFF9800);
    if (lowerStatus == 'معلق') return const Color(0xFFFFA726);
    if (lowerStatus.contains('قيد التجهيز') || lowerStatus.contains('preparing'))
      return const Color(0xFF2196F3);
    if (lowerStatus.contains('في الطريق') || lowerStatus.contains('on the way'))
      return const Color(0xFF9C27B0);
    if (lowerStatus.contains('تم التسليم') || lowerStatus.contains('delivered') ||
        lowerStatus.contains('مكتمل') || lowerStatus.contains('completed'))
      return const Color(0xFF4CAF50);
    if (lowerStatus.contains('ملغي') || lowerStatus.contains('cancelled'))
      return const Color(0xFFF44336);
    return Colors.grey;
  }

  // ======================= استعلامات (نفس الأصل) =======================
  Stream<List<DocumentSnapshot>> _getAllOrdersStream() {
    return _firestore
        .collection('orders')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs)
        .handleError((error) {
      print('❌ خطأ في استعلام جميع الطلبات: $error');
      if (error.toString().contains('index') ||
          error.toString().contains('unindexed') ||
          error.toString().contains('failed_precondition')) {
        setState(() => _indexError = true);
        return _firestore.collection('orders').snapshots().map((snapshot) {
          final docs = snapshot.docs;
          docs.sort((a, b) {
            final aData = a.data() as Map<String, dynamic>;
            final bData = b.data() as Map<String, dynamic>;
            final aCreated = aData['createdAt'] as Timestamp?;
            final bCreated = bData['createdAt'] as Timestamp?;
            if (aCreated == null && bCreated == null) return 0;
            if (aCreated == null) return 1;
            if (bCreated == null) return -1;
            return bCreated.compareTo(aCreated);
          });
          return docs;
        });
      }
      throw error;
    });
  }

  Stream<List<DocumentSnapshot>> _getCancelledOrdersStream() {
    return _firestore
        .collection('orders')
        .where('status', whereIn: ['ملغي', 'cancelled'])
        .orderBy('cancelledAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs)
        .handleError((error) {
      print('❌ خطأ في استعلام الطلبات الملغية: $error');
      if (error.toString().contains('index') ||
          error.toString().contains('unindexed') ||
          error.toString().contains('failed_precondition')) {
        setState(() => _indexError = true);
        return _firestore.collection('orders').snapshots().map((snapshot) {
          final docs = snapshot.docs;
          final cancelledDocs = docs.where((doc) {
            final data = doc.data() as Map<String, dynamic>;
            final status = data['status']?.toString().toLowerCase() ?? '';
            return status.contains('ملغي') || status.contains('cancelled');
          }).toList();
          cancelledDocs.sort((a, b) {
            final aData = a.data() as Map<String, dynamic>;
            final bData = b.data() as Map<String, dynamic>;
            final aCancelled = aData['cancelledAt'] as Timestamp?;
            final bCancelled = bData['cancelledAt'] as Timestamp?;
            if (aCancelled == null && bCancelled == null) {
              final aCreated = aData['createdAt'] as Timestamp?;
              final bCreated = bData['createdAt'] as Timestamp?;
              if (aCreated == null && bCreated == null) return 0;
              if (aCreated == null) return 1;
              if (bCreated == null) return -1;
              return bCreated.compareTo(aCreated);
            }
            if (aCancelled == null) return 1;
            if (bCancelled == null) return -1;
            return bCancelled.compareTo(aCancelled);
          });
          return cancelledDocs;
        });
      }
      throw error;
    });
  }

  Stream<List<DocumentSnapshot>> _getDeletedUsersStream() {
    return _firestore
        .collection('deleted_users')
        .orderBy('deletedAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs)
        .handleError((error) {
      print('❌ خطأ في استعلام الحسابات المحذوفة: $error');
      if (error.toString().contains('index') ||
          error.toString().contains('unindexed') ||
          error.toString().contains('failed_precondition')) {
        setState(() => _indexError = true);
        return _firestore.collection('deleted_users').snapshots().map((snapshot) {
          final docs = snapshot.docs;
          docs.sort((a, b) {
            final aData = a.data() as Map<String, dynamic>;
            final bData = b.data() as Map<String, dynamic>;
            final aDeleted = aData['deletedAt'] as Timestamp?;
            final bDeleted = bData['deletedAt'] as Timestamp?;
            if (aDeleted == null && bDeleted == null) return 0;
            if (aDeleted == null) return 1;
            if (bDeleted == null) return -1;
            return bDeleted.compareTo(aDeleted);
          });
          return docs;
        });
      }
      throw error;
    });
  }

  Stream<List<DocumentSnapshot>> _getTraderRequestsStream() {
    return _firestore
        .collection('trader_requests')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs)
        .handleError((error) {
      print('❌ خطأ في استعلام طلبات التجار: $error');
      if (error.toString().contains('index') ||
          error.toString().contains('unindexed') ||
          error.toString().contains('failed_precondition')) {
        return _firestore.collection('trader_requests').snapshots().map((snapshot) {
          final docs = snapshot.docs;
          docs.sort((a, b) {
            final aData = a.data() as Map<String, dynamic>;
            final bData = b.data() as Map<String, dynamic>;
            final aCreated = aData['createdAt'] as Timestamp?;
            final bCreated = bData['createdAt'] as Timestamp?;
            if (aCreated == null && bCreated == null) return 0;
            if (aCreated == null) return 1;
            if (bCreated == null) return -1;
            return bCreated.compareTo(aCreated);
          });
          return docs;
        });
      }
      throw error;
    });
  }

  Stream<List<DocumentSnapshot>> _getProductRequestsStream() {
    return _firestore
        .collection('product_requests')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs)
        .handleError((error) {
      print('❌ خطأ في استعلام طلبات المنتجات: $error');
      if (error.toString().contains('index') ||
          error.toString().contains('unindexed') ||
          error.toString().contains('failed_precondition')) {
        return _firestore.collection('product_requests').snapshots().map((snapshot) {
          final docs = snapshot.docs;
          docs.sort((a, b) {
            final aData = a.data() as Map<String, dynamic>;
            final bData = b.data() as Map<String, dynamic>;
            final aCreated = aData['createdAt'] as Timestamp?;
            final bCreated = bData['createdAt'] as Timestamp?;
            if (aCreated == null && bCreated == null) return 0;
            if (aCreated == null) return 1;
            if (bCreated == null) return -1;
            return bCreated.compareTo(aCreated);
          });
          return docs;
        });
      }
      throw error;
    });
  }

  Stream<List<DocumentSnapshot>> _getFeedbackStream() {
    return _firestore
        .collection('trader_feedback')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs)
        .handleError((error) {
      print('❌ خطأ في استعلام تقييمات التجار: $error');
      if (error.toString().contains('index') ||
          error.toString().contains('unindexed') ||
          error.toString().contains('failed_precondition')) {
        return _firestore.collection('trader_feedback').snapshots().map((snapshot) {
          final docs = snapshot.docs;
          docs.sort((a, b) {
            final aData = a.data() as Map<String, dynamic>;
            final bData = b.data() as Map<String, dynamic>;
            final aCreated = aData['createdAt'] as Timestamp?;
            final bCreated = bData['createdAt'] as Timestamp?;
            if (aCreated == null && bCreated == null) return 0;
            if (aCreated == null) return 1;
            if (bCreated == null) return -1;
            return bCreated.compareTo(aCreated);
          });
          return docs;
        });
      }
      throw error;
    });
  }

  Stream<List<DocumentSnapshot>> _getUsersStream() {
    return _firestore
        .collection('users')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs)
        .handleError((error) {
      print('❌ خطأ في استعلام المستخدمين: $error');
      if (error.toString().contains('index') ||
          error.toString().contains('unindexed') ||
          error.toString().contains('failed_precondition')) {
        setState(() => _indexError = true);
        return _firestore.collection('users').snapshots().map((snapshot) {
          final docs = snapshot.docs;
          docs.sort((a, b) {
            final aData = a.data() as Map<String, dynamic>;
            final bData = b.data() as Map<String, dynamic>;
            final aCreated = aData['createdAt'] as Timestamp?;
            final bCreated = bData['createdAt'] as Timestamp?;
            if (aCreated == null && bCreated == null) return 0;
            if (aCreated == null) return 1;
            if (bCreated == null) return -1;
            return bCreated.compareTo(aCreated);
          });
          return docs;
        });
      }
      throw error;
    });
  }

  Stream<List<DocumentSnapshot>> _getAdminNotificationsStream() {
    return _firestore
        .collection('admin_notifications')
        .where('read', isEqualTo: false)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs)
        .handleError((error) {
      print('❌ خطأ في استعلام الإشعارات: $error');
      if (error.toString().contains('index') ||
          error.toString().contains('unindexed') ||
          error.toString().contains('failed_precondition')) {
        return _firestore.collection('admin_notifications')
            .where('read', isEqualTo: false)
            .snapshots()
            .map((snapshot) {
          final docs = snapshot.docs;
          docs.sort((a, b) {
            final aData = a.data() as Map<String, dynamic>;
            final bData = b.data() as Map<String, dynamic>;
            final aCreated = aData['createdAt'] as Timestamp?;
            final bCreated = bData['createdAt'] as Timestamp?;
            if (aCreated == null && bCreated == null) return 0;
            if (aCreated == null) return 1;
            if (bCreated == null) return -1;
            return bCreated.compareTo(aCreated);
          });
          return docs;
        });
      }
      throw error;
    });
  }

  Future<void> _createAdminNotificationForOrder(
      String orderId, String message, String reason) async {
    try {
      final orderDoc = await _firestore.collection('orders').doc(orderId).get();
      if (!orderDoc.exists) return;
      final data = orderDoc.data() as Map<String, dynamic>;
      final auth = Provider.of<AuthService>(context, listen: false);
      final adminUserId = auth.currentUser?.uid ?? 'admin';
      final adminUserName = auth.userData?['name'] ?? 'مشرف';
      final notificationData = {
        'type': 'order_cancelled',
        'title': 'إلغاء طلب',
        'message': message,
        'orderId': orderId,
        'orderData': {
          'total': data['total'] ?? 0,
          'userName': data['userName']?.toString() ?? 'مستخدم',
          'userPhone': data['userPhone']?.toString() ?? 'بدون رقم',
          'itemsCount': (data['items'] as List?)?.length ?? 0,
        },
        'cancelledReason': reason.isNotEmpty ? reason : 'بدون سبب',
        'cancelledBy': 'admin',
        'cancelledByUserId': adminUserId,
        'cancelledByName': adminUserName,
        'read': false,
        'createdAt': FieldValue.serverTimestamp(),
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      };
      await _firestore.collection('admin_notifications').add(notificationData);
    } catch (e) {
      print('❌ خطأ في إنشاء إشعار: $e');
    }
  }

  Future<void> _markNotificationAsRead(String notificationId) async {
    try {
      await _firestore.collection('admin_notifications').doc(notificationId).update({
        'read': true,
        'readAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('⚠️ خطأ في قراءة الإشعار: $e');
    }
  }

  Future<void> _markAllNotificationsAsRead() async {
    try {
      final snapshot = await _firestore.collection('admin_notifications')
          .where('read', isEqualTo: false)
          .get();
      if (snapshot.docs.isEmpty) return;
      final batch = _firestore.batch();
      for (final doc in snapshot.docs) {
        batch.update(doc.reference, {
          'read': true,
          'readAt': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
    } catch (e) {
      print('⚠️ خطأ في قراءة جميع الإشعارات: $e');
    }
  }

  Future<void> _testNotification() async {
    try {
      final auth = Provider.of<AuthService>(context, listen: false);
      await _firestore.collection('admin_notifications').add({
        'type': 'test',
        'title': 'اختبار الإشعارات',
        'message': 'هذا إشعار اختبار من النظام',
        'read': false,
        'createdAt': FieldValue.serverTimestamp(),
        'createdBy': auth.currentUser?.uid ?? 'system',
        'createdByName': auth.userData?['name'] ?? 'نظام',
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ تم إنشاء إشعار اختبار'),
          backgroundColor: Colors.green,
        ),
      );
      setState(() {});
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('❌ خطأ في إنشاء إشعار: $e'), backgroundColor: Colors.red),
      );
    }
  }

  // ======================= إجراءات طلبات التجار (نفس الأصل) =======================
  Future<void> _approveTraderRequest(String docId, Map<String, dynamic> data) async {
    final authService = Provider.of<AuthService>(context, listen: false);
    if (!authService.isAdmin) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('❌ صلاحية المشرف غير متوفرة.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    try {
      final userId = data['userId']?.toString().trim();
      if (userId == null || userId.isEmpty) throw Exception('userId غير صالح');
      await _firestore.collection('users').doc(userId).update({
        'role': 'trader',
        'storeName': data['storeName'],
        'phone': data['phone'],
        'governorate': data['governorate'],
        'activity': data['activity'],
        'approvedAsTraderAt': FieldValue.serverTimestamp(),
      });
      await _firestore.collection('notifications').add({
        'userId': userId,
        'title': 'تم قبول طلب الانضمام',
        'body': 'أهلاً بك كتاجر في منصتنا! يمكنك الآن طلب المنتجات.',
        'type': 'trader_approved',
        'createdAt': FieldValue.serverTimestamp(),
        'read': false,
      });
      await _firestore.collection('trader_requests').doc(docId).update({
        'status': 'approved',
        'approvedAt': FieldValue.serverTimestamp(),
        'approvedBy': authService.currentUser?.uid,
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('✅ تم قبول الطلب وتحديث دور المستخدم'), backgroundColor: Colors.green),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('❌ خطأ: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _rejectTraderRequest(String docId, Map<String, dynamic> data) async {
    final authService = Provider.of<AuthService>(context, listen: false);
    if (!authService.isAdmin) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('❌ صلاحية المشرف غير متوفرة.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    final reasonController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('رفض الطلب'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('هل أنت متأكد من رفض هذا الطلب؟'),
            const SizedBox(height: 10),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(
                hintText: 'سبب الرفض (اختياري)',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('رفض'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      try {
        await _firestore.collection('trader_requests').doc(docId).update({
          'status': 'rejected',
          'rejectedReason': reasonController.text.trim(),
          'rejectedAt': FieldValue.serverTimestamp(),
          'rejectedBy': authService.currentUser?.uid,
        });
        final userId = data['userId'];
        if (userId != null) {
          await _firestore.collection('notifications').add({
            'userId': userId,
            'title': 'تم رفض طلب الانضمام',
            'body': 'نأسف، لم يتم قبول طلبك كتاجر. السبب: ${reasonController.text.isNotEmpty ? reasonController.text : 'غير محدد'}',
            'type': 'trader_rejected',
            'createdAt': FieldValue.serverTimestamp(),
            'read': false,
          });
        }
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✅ تم رفض الطلب'), backgroundColor: Colors.green),
        );
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('❌ خطأ: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _upgradeUserToTrader(String userId, Map<String, dynamic> userData) async {
    final authService = Provider.of<AuthService>(context, listen: false);
    if (!authService.isAdmin) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('❌ صلاحية المشرف غير متوفرة.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    try {
      await _firestore.collection('users').doc(userId).update({
        'role': 'trader',
        'upgradedManually': true,
        'upgradedAt': FieldValue.serverTimestamp(),
        'upgradedBy': authService.currentUser?.uid,
      });
      await _firestore.collection('notifications').add({
        'userId': userId,
        'title': 'تمت ترقيتك إلى تاجر',
        'body': 'قام المشرف بترقية حسابك إلى تاجر. يمكنك الآن استخدام ميزات التجار.',
        'type': 'upgraded_to_trader',
        'createdAt': FieldValue.serverTimestamp(),
        'read': false,
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('✅ تم ترقية المستخدم إلى تاجر'), backgroundColor: Colors.green),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('❌ خطأ: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _updateRequestStatus(String docId, String newStatus, {String? reason}) async {
    final authService = Provider.of<AuthService>(context, listen: false);
    if (!authService.isAdmin) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('❌ صلاحية المشرف غير متوفرة.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    try {
      final Map<String, dynamic> updateData = {
        'status': newStatus,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (newStatus == 'approved') {
        updateData['approvedAt'] = FieldValue.serverTimestamp();
        updateData['approvedBy'] = authService.currentUser?.uid;
      } else if (newStatus == 'rejected') {
        updateData['rejectedAt'] = FieldValue.serverTimestamp();
        updateData['rejectedBy'] = authService.currentUser?.uid;
        if (reason != null) updateData['rejectedReason'] = reason;
      }
      await _firestore.collection('product_requests').doc(docId).update(updateData);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('✅ تم تحديث الحالة'), backgroundColor: Colors.green),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('❌ خطأ: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _deleteRequest(String collection, String docId) async {
    final authService = Provider.of<AuthService>(context, listen: false);
    if (!authService.isAdmin) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('❌ صلاحية المشرف غير متوفرة.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف الطلب'),
        content: const Text('هل أنت متأكد من حذف هذا الطلب نهائياً؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      try {
        await _firestore.collection(collection).doc(docId).delete();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✅ تم الحذف'), backgroundColor: Colors.green),
        );
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('❌ خطأ: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _deleteFeedback(String docId) async {
    final authService = Provider.of<AuthService>(context, listen: false);
    if (!authService.isAdmin) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('❌ صلاحية المشرف غير متوفرة.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف التقييم'),
        content: const Text('هل أنت متأكد من حذف هذا التقييم نهائياً؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      try {
        await _firestore.collection('trader_feedback').doc(docId).delete();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✅ تم حذف التقييم'), backgroundColor: Colors.green),
        );
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('❌ خطأ: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  // ======================= دوال مساعدة للواجهة =======================
  String _calculatePercentage(int value, int total) {
    if (total <= 0) return '0.0';
    try {
      double percentage = (value / total) * 100;
      return percentage.toStringAsFixed(1);
    } catch (e) {
      return '0.0';
    }
  }

  String _getStatisticsSummary(String deliveryRate, String cancellationRate) {
    List<String> summaries = [];
    if (_deliveredOrders > 0) {
      summaries.add('✅ تم تسليم $_deliveredOrders طلب ($deliveryRate%)');
    }
    if (_cancelledOrders > 0) {
      summaries.add('❌ تم إلغاء $_cancelledOrders طلب ($cancellationRate%)');
    }
    if (_pendingOrders > 0) {
      summaries.add('⏳ $_pendingOrders طلب بحاجة للمراجعة');
    }
    if (summaries.isEmpty) {
      return 'لا توجد طلبات حتى الآن';
    }
    return summaries.join(' • ');
  }

  // تصميم حديث لبطاقة الإحصائيات (مودرن كأمازون)
  Widget _buildStatisticsCard() {
    final totalAllOrders = _totalOrders;
    final deliveryRate = _calculatePercentage(_deliveredOrders, totalAllOrders);
    final cancellationRate = _calculatePercentage(_cancelledOrders, totalAllOrders);
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.amber.shade700, Colors.amber.shade900],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(color: Colors.amber.shade300.withOpacity(0.3), blurRadius: 12, offset: const Offset(0, 6)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('📊 لوحة التحليل', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(20)),
                child: Text('${_totalOrders} طلب', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildModernStatItem('الكل', '$_totalOrders', Colors.white),
              _buildModernStatItem('المسلمة', '$_deliveredOrders', Colors.green.shade300),
              _buildModernStatItem('الملغية', '$_cancelledOrders', Colors.red.shade300),
              _buildModernStatItem('المعلقة', '$_pendingOrders', Colors.orange.shade300),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildModernRateItem('نسبة التسليم', '$deliveryRate%', Colors.green.shade300),
              _buildModernRateItem('نسبة الإلغاء', '$cancellationRate%', Colors.red.shade300),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.black26,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline, size: 18, color: Colors.white70),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _getStatisticsSummary(deliveryRate, cancellationRate),
                    style: const TextStyle(fontSize: 12, color: Colors.white70),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModernStatItem(String title, String value, Color color) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: color.withOpacity(0.2),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withOpacity(0.5)),
          ),
          child: Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
        ),
        const SizedBox(height: 6),
        Text(title, style: const TextStyle(fontSize: 12, color: Colors.white70)),
      ],
    );
  }

  Widget _buildModernRateItem(String title, String value, Color color) {
    return Column(
      children: [
        Text(title, style: const TextStyle(fontSize: 12, color: Colors.white70)),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: color.withOpacity(0.2),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(value, style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: color)),
        ),
      ],
    );
  }

  // بطاقة الطلب الحديثة (Amazon style)
  Widget _buildOrderCard(DocumentSnapshot orderDoc, BuildContext context) {
    final data = orderDoc.data() as Map<String, dynamic>;
    final String orderId = orderDoc.id;
    final String status = data['status']?.toString() ?? 'جديد';
    final String userName = data['userName']?.toString() ?? 'مستخدم';
    final double total = (data['total'] as num?)?.toDouble() ?? 0;
    final Timestamp? createdAt = data['createdAt'];
    final String? userPhone = data['userPhone']?.toString();
    final String? address = data['address']?.toString();
    final List items = data['items'] ?? [];

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: Colors.grey.shade200, width: 1),
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: Colors.white,
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // رمز الطلب
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade50,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.receipt_long, color: Colors.amber, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'طلب #${orderId.substring(0, min(8, orderId.length))}',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                            if (data['adminConfirmed'] == true) ...[
                              const SizedBox(width: 6),
                              Icon(Icons.verified, color: Colors.green.shade600, size: 14),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text('بواسطة $userName', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                        if (userPhone != null)
                          Text(userPhone, style: TextStyle(fontSize: 11, color: Colors.green.shade700)),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: _getStatusColor(status).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(status, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _getStatusColor(status))),
                      ),
                      const SizedBox(height: 6),
                      Text('${total.toStringAsFixed(2)} ج.م', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.amber)),
                    ],
                  ),
                ],
              ),
              if (address != null && address.isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(Icons.location_on_outlined, size: 14, color: Colors.grey.shade500),
                    const SizedBox(width: 6),
                    Expanded(child: Text(address, style: TextStyle(fontSize: 12, color: Colors.grey.shade600), maxLines: 1, overflow: TextOverflow.ellipsis)),
                  ],
                ),
              ],
              if (items.isNotEmpty) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.shopping_bag_outlined, size: 14, color: Colors.grey.shade500),
                    const SizedBox(width: 6),
                    Text('${items.length} منتج', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              Divider(height: 1, color: Colors.grey.shade200),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(Icons.calendar_today, size: 12, color: Colors.grey.shade500),
                      const SizedBox(width: 4),
                      Text(
                        createdAt != null ? DateFormat('yyyy-MM-dd HH:mm').format(createdAt.toDate()) : 'بدون تاريخ',
                        style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                      ),
                    ],
                  ),
                  TextButton.icon(
                    onPressed: () => _showOrderActions(context, orderId, orderDoc),
                    icon: const Icon(Icons.more_horiz, size: 16),
                    label: const Text('إجراءات'),
                    style: TextButton.styleFrom(foregroundColor: Colors.amber.shade700, padding: const EdgeInsets.symmetric(horizontal: 8)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showOrderActions(BuildContext context, String orderId, DocumentSnapshot orderDoc) {
    final data = orderDoc.data() as Map<String, dynamic>;
    final String status = data['status']?.toString() ?? 'جديد';
    final lowerStatus = status.toLowerCase();

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      backgroundColor: Colors.white,
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                const SizedBox(height: 16),
                Text('إجراءات الطلب #${orderId.substring(0, 6)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),
                _buildActionTile(Icons.visibility, 'عرض التفاصيل', () {
                  Navigator.pop(context);
                  _showOrderDetails(orderDoc, context);
                }),
                if (!lowerStatus.contains('ملغي') && !lowerStatus.contains('تم التسليم')) ...[
                  if (status == 'جديد' || status == 'new' || status == 'معلق')
                    _buildActionTile(Icons.check_circle, 'تأكيد الطلب', () {
                      Navigator.pop(context);
                      _confirmOrder(orderId, context);
                    }, color: Colors.green),
                  if (status == 'قيد التجهيز' || status.contains('preparing'))
                    _buildActionTile(Icons.local_shipping, 'تسليم الطلب', () {
                      Navigator.pop(context);
                      _deliverOrder(orderId, context);
                    }, color: Colors.purple),
                  if (!_isCancelledStatus(lowerStatus))
                    _buildActionTile(Icons.cancel, 'إلغاء الطلب', () {
                      Navigator.pop(context);
                      _adminCancelOrder(orderId, context);
                    }, color: Colors.red),
                ],
                _buildActionTile(Icons.delete_outline, 'حذف الطلب', () {
                  Navigator.pop(context);
                  Future.delayed(const Duration(milliseconds: 100), () {
                    _deleteOrder(orderId, context);
                  });
                }, color: Colors.grey),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildActionTile(IconData icon, String title, VoidCallback onTap, {Color? color}) {
    return ListTile(
      leading: Icon(icon, color: color ?? Colors.amber.shade700),
      title: Text(title, style: TextStyle(color: color ?? Colors.black87)),
      onTap: onTap,
      contentPadding: EdgeInsets.zero,
    );
  }

  bool _isCancelledStatus(String status) => status.contains('ملغي') || status.contains('cancelled');

  Future<void> _adminCancelOrder(String orderId, BuildContext context) async {
    final authService = Provider.of<AuthService>(context, listen: false);
    if (!authService.isAdmin) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('❌ صلاحية المشرف غير متوفرة.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    final reasonController = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('إلغاء الطلب'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('هل أنت متأكد من إلغاء هذا الطلب؟'),
            const SizedBox(height: 10),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(hintText: 'سبب الإلغاء (اختياري)', border: OutlineInputBorder()),
              maxLines: 3,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('تراجع')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), style: ElevatedButton.styleFrom(backgroundColor: Colors.red), child: const Text('تأكيد الإلغاء')),
        ],
      ),
    );
    if (result == true) {
      try {
        final reason = reasonController.text.trim();
        await _firestore.collection('orders').doc(orderId).update({
          'status': 'ملغي',
          'cancelledReason': reason.isNotEmpty ? reason : 'تم الإلغاء من قبل المشرف',
          'cancelledAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        await _createAdminNotificationForOrder(orderId, 'تم الإلغاء من قبل المشرف', reason);
        await _loadStatistics();
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('✅ تم إلغاء الطلب بنجاح'), backgroundColor: Colors.green));
        }
      } catch (error) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('❌ حدث خطأ: ${error.toString()}'), backgroundColor: Colors.red));
        }
      }
    }
  }

  Future<void> _confirmOrder(String orderId, BuildContext context) async {
    final authService = Provider.of<AuthService>(context, listen: false);
    if (!authService.isAdmin) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('❌ صلاحية المشرف غير متوفرة.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    try {
      await _firestore.collection('orders').doc(orderId).update({
        'status': 'قيد التجهيز',
        'adminConfirmed': true,
        'confirmedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      await _loadStatistics();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('✅ تم تأكيد الطلب'), backgroundColor: Colors.green));
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('❌ خطأ: $error'), backgroundColor: Colors.red));
      }
    }
  }

  Future<void> _deliverOrder(String orderId, BuildContext context) async {
    final authService = Provider.of<AuthService>(context, listen: false);
    if (!authService.isAdmin) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('❌ صلاحية المشرف غير متوفرة.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    try {
      final orderDoc = await _firestore.collection('orders').doc(orderId).get();
      if (!orderDoc.exists) return;
      await _firestore.collection('orders').doc(orderId).update({
        'status': 'تم التسليم',
        'deliveredAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      await _loadStatistics();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('✅ تم تسليم الطلب'), backgroundColor: Colors.green));
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('❌ خطأ: $error'), backgroundColor: Colors.red));
      }
    }
  }

  void _showOrderDetails(DocumentSnapshot orderDoc, BuildContext context) {
    final data = orderDoc.data() as Map<String, dynamic>;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      backgroundColor: Colors.white,
      builder: (context) => _buildOrderDetailsSheet(data, orderDoc.id),
    );
  }

  // ======================= عرض تفاصيل الطلب الكاملة (مع العنوان والخصم) [نفس المحتوى لكن شكل حديث] =======================
  Widget _buildOrderDetailsSheet(Map<String, dynamic> data, String orderId) {
    final items = data['items'] as List<dynamic>? ?? [];
    final total = (data['total'] ?? 0).toDouble();
    final String status = data['status']?.toString() ?? 'جديد';
    final String lowerStatus = status.toLowerCase();

    final bool hasDiscount = data.containsKey('discountCode') && data['discountCode'] != null;
    final String? discountCode = data['discountCode']?.toString();
    final int? discountValue = data['discountValue'] as int?;
    final double discountAmount = (data['discountAmount'] as num?)?.toDouble() ?? 0.0;
    final double totalBeforeDiscount = (data['totalBeforeDiscount'] as num?)?.toDouble() ?? total;
    final double shippingCost = (data['shippingCost'] as num?)?.toDouble() ?? 0.0;

    return Container(
      padding: const EdgeInsets.all(20),
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(child: Text('تفاصيل الطلب #${orderId.substring(0, 8)}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold))),
                IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
              ],
            ),
            const Divider(),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [Colors.amber.shade50, Colors.amber.shade100]),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('حالة الطلب', style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: _getStatusColor(status).withOpacity(0.2),
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: Text(status, style: TextStyle(color: _getStatusColor(status), fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('الإجمالي', style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
                      const SizedBox(height: 4),
                      Text('${total.toStringAsFixed(2)} ج.م', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.amber)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            if (hasDiscount) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.green.shade50, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.green.shade200)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('🎟️ معلومات الخصم', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 8),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text('كود الخصم:', style: TextStyle(color: Colors.grey.shade700)), Text(discountCode ?? 'غير محدد', style: const TextStyle(fontWeight: FontWeight.bold))]),
                    const SizedBox(height: 4),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text('نسبة الخصم:', style: TextStyle(color: Colors.grey.shade700)), Text('$discountValue%', style: const TextStyle(fontWeight: FontWeight.bold))]),
                    const SizedBox(height: 4),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text('قيمة الخصم:', style: TextStyle(color: Colors.grey.shade700)), Text('- ${discountAmount.toStringAsFixed(2)} ج.م', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red))]),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
            const Text('👤 معلومات العميل', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 8),
            _buildInfoRowModern('الاسم:', data['userName']?.toString() ?? 'غير محدد', Icons.person),
            _buildInfoRowModern('البريد الإلكتروني:', data['userEmail']?.toString() ?? 'غير محدد', Icons.email),
            _buildInfoRowModern('الهاتف:', data['userPhone']?.toString() ?? 'غير محدد', Icons.phone),
            const SizedBox(height: 16),
            const Text('📍 عنوان التوصيل', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 8),
            if (data['address'] != null && data['address'].toString().isNotEmpty)
              _buildInfoRowModern('العنوان:', data['address'].toString(), Icons.location_on),
            if (data['governorate'] != null && data['governorate'].toString().isNotEmpty)
              _buildInfoRowModern('المحافظة:', data['governorate'].toString(), Icons.location_city),
            if (data['city'] != null && data['city'].toString().isNotEmpty)
              _buildInfoRowModern('المدينة:', data['city'].toString(), Icons.location_city),
            if (data['area'] != null && data['area'].toString().isNotEmpty)
              _buildInfoRowModern('المنطقة:', data['area'].toString(), Icons.map),
            if (data['building'] != null && data['building'].toString().isNotEmpty)
              _buildInfoRowModern('المبنى:', data['building'].toString(), Icons.home),
            if (data['floor'] != null && data['floor'].toString().isNotEmpty)
              _buildInfoRowModern('الطابق:', data['floor'].toString(), Icons.stairs),
            if (data['apartment'] != null && data['apartment'].toString().isNotEmpty)
              _buildInfoRowModern('الشقة:', data['apartment'].toString(), Icons.door_front_door),
            if (data['placeName'] != null && data['placeName'].toString().isNotEmpty)
              _buildInfoRowModern('اسم المكان:', data['placeName'].toString(), Icons.place),
            const SizedBox(height: 16),
            const Text('📅 تواريخ الطلب', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 8),
            if (data['createdAt'] != null) _buildInfoRowModern('تاريخ الطلب:', _formatDate(data['createdAt']), Icons.calendar_today),
            if (data['confirmedAt'] != null) _buildInfoRowModern('تاريخ التأكيد:', _formatDate(data['confirmedAt']), Icons.check_circle),
            if (data['deliveredAt'] != null) _buildInfoRowModern('تاريخ التسليم:', _formatDate(data['deliveredAt']), Icons.local_shipping),
            if (data['cancelledAt'] != null) _buildInfoRowModern('تاريخ الإلغاء:', _formatDate(data['cancelledAt']), Icons.cancel),
            if (data['updatedAt'] != null) _buildInfoRowModern('آخر تحديث:', _formatDate(data['updatedAt']), Icons.update),
            const SizedBox(height: 16),
            const Text('🛒 المنتجات المطلوبة', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 8),
            if (items.isEmpty)
              const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Text('لا توجد منتجات', style: TextStyle(color: Colors.grey)))
            else
              ...items.map((item) {
                final name = item['name']?.toString() ?? 'منتج';
                final quantity = item['quantity'] ?? 1;
                final price = (item['price'] ?? 0).toDouble();
                final totalItem = (quantity as num).toDouble() * price;
                final originalPrice = (item['originalPrice'] as num?)?.toDouble();
                final bool hasDiscountOnItem = originalPrice != null && originalPrice > price;
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: ListTile(
                    leading: const Icon(Icons.shopping_bag, color: Colors.amber),
                    title: Text(name),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('الكمية: $quantity كجم'),
                        if (hasDiscountOnItem) Row(children: [Text('السعر الأصلي: ${originalPrice.toStringAsFixed(2)} ج.م', style: const TextStyle(decoration: TextDecoration.lineThrough, color: Colors.grey, fontSize: 12)), const SizedBox(width: 8), Text('بعد الخصم: ', style: const TextStyle(fontSize: 12))]),
                        Text('السعر: ${price.toStringAsFixed(2)} ج.م/كجم', style: TextStyle(fontSize: 12, color: hasDiscountOnItem ? Colors.green : Colors.black)),
                      ],
                    ),
                    trailing: Text('${totalItem.toStringAsFixed(2)} ج.م', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.amber)),
                  ),
                );
              }).toList(),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.grey.shade50, borderRadius: BorderRadius.circular(20)),
              child: Column(
                children: [
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('الإجمالي قبل الخصم:'), Text('${totalBeforeDiscount.toStringAsFixed(2)} ج.م', style: const TextStyle(fontWeight: FontWeight.bold))]),
                  const SizedBox(height: 4),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('قيمة الخصم:'), Text('- ${discountAmount.toStringAsFixed(2)} ج.م', style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold))]),
                  const SizedBox(height: 4),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('مصاريف الشحن:'), Text(shippingCost == 0 ? 'مجاني' : '${shippingCost.toStringAsFixed(2)} ج.م', style: TextStyle(color: shippingCost == 0 ? Colors.green : Colors.black, fontWeight: FontWeight.bold))]),
                  const Divider(height: 20),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('الإجمالي النهائي:', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)), Text('${total.toStringAsFixed(2)} ج.م', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.amber))]),
                ],
              ),
            ),
            if (lowerStatus.contains('ملغي') && data['cancelledReason'] != null) ...[
              const SizedBox(height: 16),
              Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(16)), child: Row(children: [const Icon(Icons.info_outline, color: Colors.red), const SizedBox(width: 8), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('سبب الإلغاء:', style: TextStyle(fontWeight: FontWeight.bold)), Text(data['cancelledReason'].toString()), if (data['cancelledBy'] != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text('تم الإلغاء بواسطة: ${data['cancelledBy']}', style: const TextStyle(fontSize: 12, color: Colors.grey))) ])) ])),
            ],
            const SizedBox(height: 20),
            OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('إغلاق'), style: OutlinedButton.styleFrom(minimumSize: const Size(double.infinity, 45), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)))),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRowModern(String label, String value, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.amber.shade700),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ======================= دالة حذف الطلب (نفس الأصل) =======================
  Future<void> _deleteOrder(String orderId, BuildContext context) async {
    print('🚀 _deleteOrder called with orderId: $orderId');

    final authService = Provider.of<AuthService>(context, listen: false);
    if (!authService.isAdmin) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('❌ صلاحية المشرف غير متوفرة.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final TextEditingController reasonController = TextEditingController();

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('حذف الطلب'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('هل أنت متأكد من حذف هذا الطلب؟'),
            const SizedBox(height: 10),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(
                hintText: 'سبب الحذف (اختياري)',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              print('❌ الضغط على إلغاء');
              Navigator.pop(context, false);
            },
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () {
              print('✅ الضغط على حذف (تأكيد)');
              Navigator.pop(context, true);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('حذف'),
          ),
        ],
      ),
    );

    print('📌 result from dialog: $result');

    if (result == true) {
      try {
        final docSnapshot = await _firestore.collection('orders').doc(orderId).get();
        if (!docSnapshot.exists) {
          print('⚠️ الطلب غير موجود');
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('الطلب غير موجود'), backgroundColor: Colors.orange),
            );
          }
          return;
        }
        print('✅ الطلب موجود، جاهز للحذف');

        try {
          final notifications = await _firestore
              .collection('admin_notifications')
              .where('orderId', isEqualTo: orderId)
              .get();
          print('📦 عدد الإشعارات المرتبطة: ${notifications.docs.length}');
          if (notifications.docs.isNotEmpty) {
            final batch = _firestore.batch();
            for (final doc in notifications.docs) {
              batch.delete(doc.reference);
            }
            await batch.commit();
            print('✅ تم حذف الإشعارات بنجاح');
          }
        } catch (e) {
          print('⚠️ فشل حذف الإشعارات: $e');
        }

        await _firestore.collection('orders').doc(orderId).delete();
        print('✅ تم حذف الطلب بنجاح');

        await _loadStatistics();
        print('📊 تم تحديث الإحصائيات');

        setState(() {});

        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('✅ تم حذف الطلب'), backgroundColor: Colors.green),
          );
        }
      } catch (error) {
        print('❌ خطأ في الحذف: $error');
        if (error is FirebaseException) {
          print('   الكود: ${error.code}');
          print('   الرسالة: ${error.message}');
        }
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('❌ خطأ: $error'), backgroundColor: Colors.red),
          );
        }
      }
    }
  }

  Future<void> _deleteDeletedUserRecord(String docId, BuildContext context) async {
    final authService = Provider.of<AuthService>(context, listen: false);
    if (!authService.isAdmin) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('❌ صلاحية المشرف غير متوفرة.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('حذف سجل الحساب'),
        content: const Text('هل أنت متأكد من حذف هذا السجل بشكل نهائي؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), style: ElevatedButton.styleFrom(backgroundColor: Colors.red), child: const Text('حذف')),
        ],
      ),
    );
    if (confirm == true) {
      try {
        await _firestore.collection('deleted_users').doc(docId).delete();
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('✅ تم حذف السجل'), backgroundColor: Colors.green));
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('❌ خطأ: $e'), backgroundColor: Colors.red));
        }
      }
    }
  }

  // ======================= الإشعارات (نفس الأصل مع تصميم حديث) =======================
  void _showNotifications(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      backgroundColor: Colors.white,
      builder: (context) => _buildNotificationsSheet(context),
    );
  }

  Widget _buildNotificationsSheet(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('🔔 إشعارات النظام', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
            ],
          ),
          const Divider(),
          const SizedBox(height: 8),
          Expanded(
            child: StreamBuilder<List<DocumentSnapshot>>(
              stream: _getAdminNotificationsStream(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.error, color: Colors.red),
                        const SizedBox(height: 8),
                        const Text('خطأ في تحميل الإشعارات'),
                        const SizedBox(height: 8),
                        ElevatedButton(onPressed: () => _showNotifications(context), child: const Text('إعادة المحاولة')),
                      ],
                    ),
                  );
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final notifications = snapshot.data ?? [];
                if (notifications.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.notifications_none, size: 60, color: Colors.grey.shade300),
                        const SizedBox(height: 16),
                        const Text('لا توجد إشعارات جديدة'),
                      ],
                    ),
                  );
                }
                return ListView.builder(
                  itemCount: notifications.length,
                  itemBuilder: (context, index) {
                    final doc = notifications[index];
                    final data = doc.data() as Map<String, dynamic>;
                    final String notificationId = doc.id;
                    final String type = data['type']?.toString() ?? '';
                    final String message = data['message']?.toString() ?? '';
                    final String? orderId = data['orderId']?.toString();
                    final String? cancelledReason = data['cancelledReason']?.toString();
                    final String? cancelledBy = data['cancelledByName']?.toString();
                    final Timestamp? timestamp = data['createdAt'];
                    Color cardColor = Colors.blue.shade50;
                    IconData icon = Icons.notifications;
                    String title = 'إشعار نظام';
                    if (type == 'order_cancelled') {
                      cardColor = Colors.red.shade50;
                      icon = Icons.cancel;
                      title = 'إلغاء طلب';
                    } else if (type == 'new_order') {
                      cardColor = Colors.green.shade50;
                      icon = Icons.shopping_bag;
                      title = 'طلب جديد';
                    }
                    DateTime notificationTime = timestamp?.toDate() ?? DateTime.now();
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      color: cardColor,
                      child: ListTile(
                        leading: Icon(icon, color: type == 'order_cancelled' ? Colors.red : type == 'new_order' ? Colors.green : Colors.blue),
                        title: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title, style: TextStyle(fontWeight: FontWeight.bold, color: type == 'order_cancelled' ? Colors.red : type == 'new_order' ? Colors.green : Colors.blue, fontSize: 14)),
                            Text(message, style: const TextStyle(fontSize: 13)),
                          ],
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (orderId != null) Text('رقم الطلب: ${orderId.substring(0, 6)}', style: const TextStyle(fontSize: 12)),
                            if (cancelledReason != null) Text('السبب: $cancelledReason', style: const TextStyle(fontSize: 12)),
                            if (cancelledBy != null) Text('بواسطة: $cancelledBy', style: const TextStyle(fontSize: 12)),
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(DateFormat('yyyy-MM-dd HH:mm').format(notificationTime), style: const TextStyle(fontSize: 11, color: Colors.grey)),
                            ),
                          ],
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.check_circle, size: 18, color: Colors.green),
                          onPressed: () {
                            _markNotificationAsRead(notificationId);
                            setState(() {});
                          },
                          tooltip: 'تحديد كمقروء',
                        ),
                        onTap: () {
                          if (orderId != null) {
                            Navigator.pop(context);
                            _openOrderDetails(orderId, context);
                          }
                        },
                      ),
                    );
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                _markAllNotificationsAsRead();
                Navigator.pop(context);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('✅ تم تحديد جميع الإشعارات كمقروءة'), backgroundColor: Colors.green),
                  );
                }
              },
              style: ElevatedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30))),
              child: const Text('تحديد الكل كمقروء'),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openOrderDetails(String orderId, BuildContext context) async {
    try {
      final orderDoc = await _firestore.collection('orders').doc(orderId).get();
      if (orderDoc.exists) {
        _showOrderDetails(orderDoc, context);
      } else {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('❌ لم يتم العثور على الطلب'), backgroundColor: Colors.red));
        }
      }
    } catch (error) {
      print('❌ خطأ في فتح تفاصيل الطلب: $error');
    }
  }

  // ======================= تبويب المستخدمين (تصميم حديث) =======================
  Widget _buildUsersTab(BuildContext context) {
    return StreamBuilder<List<DocumentSnapshot>>(
      stream: _getUsersStream(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error, size: 60, color: Colors.red),
                const SizedBox(height: 16),
                const Text('حدث خطأ في تحميل المستخدمين'),
                const SizedBox(height: 8),
                ElevatedButton(onPressed: () => setState(() {}), child: const Text('إعادة المحاولة')),
              ],
            ),
          );
        }
        final users = snapshot.data ?? [];
        if (users.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.people_outline, size: 80, color: Colors.grey.shade300),
                const SizedBox(height: 16),
                const Text('لا يوجد مستخدمين بعد', style: TextStyle(fontSize: 16)),
              ],
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: () async => setState(() {}),
          child: ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: users.length,
            itemBuilder: (context, index) {
              final doc = users[index];
              final data = doc.data() as Map<String, dynamic>;
              final String userId = doc.id;
              final String name = data['name'] ?? 'غير معروف';
              final String email = data['email'] ?? 'لا يوجد بريد';
              final String? phone = data['phone'];
              final String role = data['role'] ?? 'user';
              final Timestamp? createdAt = data['createdAt'];
              final bool isTrader = role == 'trader';
              final bool isAdmin = role == 'admin';

              return Card(
                margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                elevation: 0,
                child: Container(
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.grey.shade200)),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: isAdmin ? Colors.purple.shade50 : isTrader ? Colors.amber.shade50 : Colors.blue.shade50,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                isAdmin ? Icons.admin_panel_settings : isTrader ? Icons.store : Icons.person,
                                color: isAdmin ? Colors.purple : isTrader ? Colors.amber.shade700 : Colors.blue,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                  const SizedBox(height: 2),
                                  Text(email, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                                  if (phone != null) Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Text(phone, style: const TextStyle(fontSize: 12, color: Colors.green)),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: isAdmin ? Colors.purple : isTrader ? Colors.amber.shade700 : Colors.blue,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                isAdmin ? 'مشرف' : isTrader ? 'تاجر' : 'مستخدم',
                                style: const TextStyle(color: Colors.white, fontSize: 11),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        const Divider(height: 1),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.calendar_today, size: 12, color: Colors.grey),
                                const SizedBox(width: 4),
                                Text('تاريخ التسجيل: ${_formatDate(createdAt)}', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                              ],
                            ),
                            if (!isAdmin && !isTrader)
                              ElevatedButton.icon(
                                onPressed: () => _upgradeUserToTrader(userId, data),
                                icon: const Icon(Icons.upgrade, size: 14),
                                label: const Text('ترقية لتاجر', style: TextStyle(fontSize: 11)),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.amber.shade700,
                                  foregroundColor: Colors.white,
                                  minimumSize: const Size(0, 30),
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  // ======================= تبويب طلبات المنتجات (تصميم حديث) =======================
  Widget _buildProductRequestsTab(BuildContext context) {
    return StreamBuilder<List<DocumentSnapshot>>(
      stream: _getProductRequestsStream(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error, size: 60, color: Colors.red),
                const SizedBox(height: 16),
                const Text('حدث خطأ في تحميل طلبات المنتجات'),
                const SizedBox(height: 8),
                ElevatedButton(onPressed: () => setState(() {}), child: const Text('إعادة المحاولة')),
              ],
            ),
          );
        }
        final requests = snapshot.data ?? [];
        if (requests.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.inventory, size: 80, color: Colors.grey.shade300),
                const SizedBox(height: 16),
                const Text('لا توجد طلبات منتجات جديدة', style: TextStyle(fontSize: 16)),
              ],
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: () async => setState(() {}),
          child: ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: requests.length,
            itemBuilder: (context, index) {
              final doc = requests[index];
              final data = doc.data() as Map<String, dynamic>;
              final String docId = doc.id;
              final String productName = data['productName'] ?? 'غير معروف';
              final String expectedQuantity = data['expectedQuantity'] ?? 'غير محدد';
              final String phone = data['phone'] ?? 'غير متوفر';
              final String email = data['userEmail'] ?? 'بدون بريد';
              final String status = data['status'] ?? 'pending';
              final Timestamp? createdAt = data['createdAt'];
              final String? imageUrl = data['imageUrl'];
              final String? description = data['productDescription'];

              return GestureDetector(
                onTap: () {
                  showDialog(
                    context: context,
                    builder: (context) => AlertDialog(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      title: Text(productName),
                      content: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('الكمية: $expectedQuantity'),
                          Text('رقم الموبايل: $phone'),
                          Text('البريد الإلكتروني: $email'),
                          if (description != null && description.isNotEmpty) Text('الوصف: $description'),
                          if (createdAt != null) Text('التاريخ: ${_formatDate(createdAt)}'),
                          Text('الحالة: ${status == 'approved' ? 'مقبول' : status == 'rejected' ? 'مرفوض' : 'قيد الانتظار'}'),
                        ],
                      ),
                      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('إغلاق'))],
                    ),
                  );
                },
                child: Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: Colors.grey.shade200)),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (imageUrl != null && imageUrl.isNotEmpty)
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.network(imageUrl, width: 50, height: 50, fit: BoxFit.cover),
                              ),
                            if (imageUrl != null && imageUrl.isNotEmpty) const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(productName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                  const SizedBox(height: 4),
                                  Text('الكمية: $expectedQuantity', style: const TextStyle(fontSize: 13)),
                                  Text('رقم الموبايل: $phone', style: const TextStyle(fontSize: 13, color: Colors.green)),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: status == 'approved' ? Colors.green : status == 'rejected' ? Colors.red : Colors.orange,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                status == 'approved' ? 'مقبول' : status == 'rejected' ? 'مرفوض' : 'قيد الانتظار',
                                style: const TextStyle(color: Colors.white, fontSize: 11),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(Icons.email, size: 14, color: Colors.blue),
                            const SizedBox(width: 4),
                            Expanded(child: Text(email, style: const TextStyle(fontSize: 12))),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('تاريخ الطلب: ${_formatDate(createdAt)}', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                            Row(
                              children: [
                                if (status == 'pending') ...[
                                  ElevatedButton(
                                    onPressed: () => _updateRequestStatus(docId, 'approved'),
                                    style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white, minimumSize: const Size(60, 30), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30))),
                                    child: const Text('قبول'),
                                  ),
                                  const SizedBox(width: 8),
                                  ElevatedButton(
                                    onPressed: () => _updateRequestStatus(docId, 'rejected', reason: 'رفض من الأدمن'),
                                    style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white, minimumSize: const Size(60, 30), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30))),
                                    child: const Text('رفض'),
                                  ),
                                ] else ...[
                                  IconButton(
                                    icon: const Icon(Icons.delete, color: Colors.grey),
                                    onPressed: () => _deleteRequest('product_requests', docId),
                                    tooltip: 'حذف',
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  // ======================= تبويب التقييمات (تصميم حديث) =======================
  Widget _buildFeedbackTab(BuildContext context) {
    return StreamBuilder<List<DocumentSnapshot>>(
      stream: _getFeedbackStream(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error, size: 60, color: Colors.red),
                const SizedBox(height: 16),
                const Text('حدث خطأ في تحميل التقييمات'),
                const SizedBox(height: 8),
                ElevatedButton(onPressed: () => setState(() {}), child: const Text('إعادة المحاولة')),
              ],
            ),
          );
        }
        final feedbacks = snapshot.data ?? [];
        if (feedbacks.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.rate_review, size: 80, color: Colors.grey.shade300),
                const SizedBox(height: 16),
                const Text('لا توجد تقييمات من التجار', style: TextStyle(fontSize: 16)),
              ],
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: () async => setState(() {}),
          child: ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: feedbacks.length,
            itemBuilder: (context, index) {
              final doc = feedbacks[index];
              final data = doc.data() as Map<String, dynamic>;
              final String docId = doc.id;
              final double rating = (data['rating'] ?? 3).toDouble();
              final String comment = data['comment'] ?? '';
              final String email = data['userEmail'] ?? 'بدون بريد';
              final Timestamp? createdAt = data['createdAt'];

              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: Colors.grey.shade200)),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Row(
                            children: List.generate(5, (i) => Icon(i < rating.round() ? Icons.star : Icons.star_border, color: Colors.amber, size: 18)),
                          ),
                          const Spacer(),
                          Text(_formatDate(createdAt), style: const TextStyle(fontSize: 11, color: Colors.grey)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(comment, style: const TextStyle(fontSize: 14)),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.email, size: 14, color: Colors.blue),
                          const SizedBox(width: 4),
                          Expanded(child: Text(email, style: const TextStyle(fontSize: 12))),
                          IconButton(
                            icon: const Icon(Icons.delete, color: Colors.grey),
                            onPressed: () => _deleteFeedback(docId),
                            tooltip: 'حذف',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  // ======================= تبويب الطلبات الملغية (تصميم حديث) =======================
  Widget _buildCancelledOrdersTab(BuildContext context) {
    return StreamBuilder<List<DocumentSnapshot>>(
      stream: _getCancelledOrdersStream(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error, size: 60, color: Colors.red),
                const SizedBox(height: 16),
                const Text('حدث خطأ في تحميل الطلبات الملغية'),
                const SizedBox(height: 8),
                ElevatedButton(onPressed: () => setState(() {}), child: const Text('إعادة المحاولة')),
              ],
            ),
          );
        }
        final cancelledOrders = snapshot.data ?? [];
        if (cancelledOrders.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.history_toggle_off, size: 80, color: Colors.grey.shade300),
                const SizedBox(height: 20),
                const Text('لا توجد طلبات ملغية', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                const Text('لم يتم إلغاء أي طلبات بعد', style: TextStyle(color: Colors.grey)),
              ],
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: () async {
            setState(() {});
            await _loadStatistics();
          },
          child: ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: cancelledOrders.length,
            itemBuilder: (context, index) => _buildOrderCard(cancelledOrders[index], context),
          ),
        );
      },
    );
  }

  // ======================= تبويب الحسابات المحذوفة (تصميم حديث) =======================
  Widget _buildDeletedUsersTab(BuildContext context) {
    return StreamBuilder<List<DocumentSnapshot>>(
      stream: _getDeletedUsersStream(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error, size: 60, color: Colors.red),
                const SizedBox(height: 16),
                const Text('حدث خطأ في تحميل الحسابات المحذوفة'),
                const SizedBox(height: 8),
                ElevatedButton(onPressed: () => setState(() {}), child: const Text('إعادة المحاولة')),
              ],
            ),
          );
        }
        final deletedUsers = snapshot.data ?? [];
        if (deletedUsers.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.delete_sweep, size: 80, color: Colors.grey.shade300),
                const SizedBox(height: 20),
                const Text('لا توجد حسابات محذوفة', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                const Text('عندما يحذف المستخدمون حساباتهم ستظهر هنا', style: TextStyle(color: Colors.grey)),
              ],
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: () async => setState(() {}),
          child: ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: deletedUsers.length,
            itemBuilder: (context, index) {
              final doc = deletedUsers[index];
              final data = doc.data() as Map<String, dynamic>;
              final String name = data['name'] ?? 'غير معروف';
              final String email = data['email'] ?? 'لا يوجد بريد';
              final String phone = data['phone'] ?? 'لا يوجد رقم';
              final Timestamp? deletedAt = data['deletedAt'];
              final String userId = data['userId'] ?? '';

              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: Colors.grey.shade200)),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(color: Colors.red.shade50, shape: BoxShape.circle),
                            child: const Icon(Icons.person_off, color: Colors.red),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                const SizedBox(height: 2),
                                Text(email, style: const TextStyle(fontSize: 12, color: Colors.blue)),
                                if (phone.isNotEmpty) Text(phone, style: const TextStyle(fontSize: 12, color: Colors.green)),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(color: Colors.grey.shade200, borderRadius: BorderRadius.circular(20)),
                                child: Text('ID: ${userId.substring(0, min(6, userId.length))}', style: const TextStyle(fontSize: 10, color: Colors.grey)),
                              ),
                              const SizedBox(height: 4),
                              Text(_formatDate(deletedAt), style: const TextStyle(fontSize: 11, color: Colors.grey)),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Divider(height: 1),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.calendar_today, size: 12, color: Colors.red),
                              const SizedBox(width: 4),
                              Text('تاريخ الحذف: ${_formatDate(deletedAt)}', style: const TextStyle(fontSize: 11, color: Colors.red)),
                            ],
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, size: 18, color: Colors.grey),
                            onPressed: () => _deleteDeletedUserRecord(doc.id, context),
                            tooltip: 'حذف السجل نهائياً',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  // ======================= تبويب الخصومات (نفس الأصل) =======================
  Widget _buildDiscountsTab(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: _firestore.collection('products').snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text('خطأ: ${snapshot.error}'));
        }
        final products = snapshot.data!.docs;
        if (products.isEmpty) {
          return const Center(child: Text('لا توجد منتجات'));
        }
        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: products.length,
          itemBuilder: (ctx, index) {
            final doc = products[index];
            final data = doc.data() as Map<String, dynamic>;
            final productId = doc.id;
            final name = data['name'] ?? 'بدون اسم';
            final price = (data['price'] as num?)?.toDouble() ?? 0.0;
            final discount = (data['discountPercentage'] as num?)?.toInt() ?? 0;
            final discountedPrice = price * (1 - discount / 100);
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: Colors.grey.shade200)),
              child: ListTile(
                title: Text(name),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('السعر الأصلي: ${price.toStringAsFixed(2)} ج.م'),
                    if (discount > 0)
                      Text('بعد الخصم: ${discountedPrice.toStringAsFixed(2)} ج.م'),
                  ],
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('$discount%', style: const TextStyle(fontWeight: FontWeight.bold)),
                    IconButton(
                      icon: const Icon(Icons.edit, color: Colors.amber),
                      onPressed: () => _showDiscountDialog(productId, name, discount),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showDiscountDialog(String productId, String productName, int currentDiscount) {
    final controller = TextEditingController(text: currentDiscount.toString());
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('تحديد خصم لـ $productName'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'نسبة الخصم (%)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () {
              int? perc = int.tryParse(controller.text);
              if (perc != null && perc >= 0 && perc <= 100) {
                _updateDiscount(productId, perc);
                Navigator.pop(ctx);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('أدخل نسبة صحيحة بين 0 و100'), backgroundColor: Colors.red),
                );
              }
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  Future<void> _updateDiscount(String productId, int percentage) async {
    try {
      await _firestore.collection('products').doc(productId).update({
        'discountPercentage': percentage,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تحديث الخصم بنجاح'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('خطأ: $e'), backgroundColor: Colors.red),
      );
    }
  }

  // ======================= إحصائيات زمنية جديدة (تمت الإضافة) =======================
  Future<Map<String, Map<String, dynamic>>> _getTimeStats() async {
    final now = DateTime.now();
    final startHour = DateTime(now.year, now.month, now.day, now.hour);
    final startDay = DateTime(now.year, now.month, now.day);
    final startWeek = now.subtract(const Duration(days: 7));
    final startMonth = now.subtract(const Duration(days: 30));

    // نجلب الطلبات من آخر شهر فقط لتحسين الأداء
    final snapshot = await _firestore
        .collection('orders')
        .where('createdAt', isGreaterThanOrEqualTo: Timestamp.fromDate(startMonth))
        .get();

    Map<String, Map<String, dynamic>> stats = {
      'hour': {'count': 0, 'total': 0.0},
      'day': {'count': 0, 'total': 0.0},
      'week': {'count': 0, 'total': 0.0},
      'month': {'count': 0, 'total': 0.0},
    };

    for (var doc in snapshot.docs) {
      final data = doc.data() as Map<String, dynamic>;
      final createdAt = (data['createdAt'] as Timestamp).toDate();
      final total = (data['total'] as num?)?.toDouble() ?? 0.0;
      if (createdAt.isAfter(startHour)) {
        stats['hour']!['count'] = stats['hour']!['count'] + 1;
        stats['hour']!['total'] = stats['hour']!['total'] + total;
      }
      if (createdAt.isAfter(startDay)) {
        stats['day']!['count'] = stats['day']!['count'] + 1;
        stats['day']!['total'] = stats['day']!['total'] + total;
      }
      if (createdAt.isAfter(startWeek)) {
        stats['week']!['count'] = stats['week']!['count'] + 1;
        stats['week']!['total'] = stats['week']!['total'] + total;
      }
      if (createdAt.isAfter(startMonth)) {
        stats['month']!['count'] = stats['month']!['count'] + 1;
        stats['month']!['total'] = stats['month']!['total'] + total;
      }
    }
    return stats;
  }

  Widget _buildTimeStatsTab(BuildContext context) {
    return FutureBuilder<Map<String, Map<String, dynamic>>>(
      future: _getTimeStats(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text('خطأ: ${snapshot.error}'));
        }
        final stats = snapshot.data!;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildStatCard('🕐 آخر ساعة', stats['hour']!),
            _buildStatCard('📆 آخر 24 ساعة', stats['day']!),
            _buildStatCard('📅 آخر 7 أيام', stats['week']!),
            _buildStatCard('🗓️ آخر 30 يوم', stats['month']!),
          ],
        );
      },
    );
  }

  Widget _buildStatCard(String title, Map<String, dynamic> data) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        leading: const Icon(Icons.access_time, color: Colors.amber),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(
          'عدد الطلبات: ${data['count']}\nإجمالي المبيعات: ${data['total'].toStringAsFixed(2)} ج.م',
        ),
        isThreeLine: true,
      ),
    );
  }

  // ======================= شاشة الوصول الممنوع (تصميم حديث) =======================
  Widget _buildAccessDeniedScreen() {
    return Scaffold(
      appBar: AppBar(title: const Text('إدارة الطلبات'), backgroundColor: Colors.red),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.block, size: 80, color: Colors.red),
            const SizedBox(height: 20),
            const Text('غير مصرح لك بالوصول لهذه الصفحة', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.red), textAlign: TextAlign.center),
            const SizedBox(height: 10),
            const Text('أنت لست مشرفاً في النظام', style: TextStyle(fontSize: 14, color: Colors.grey), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorMessage() {
    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.red)),
      child: Row(
        children: [
          const Icon(Icons.error, color: Colors.red),
          const SizedBox(width: 8),
          Expanded(child: Text(_errorMessage!, style: const TextStyle(color: Colors.red))),
          IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () => setState(() => _errorMessage = null)),
        ],
      ),
    );
  }

  int min(int a, int b) => a < b ? a : b;

  @override
  Widget build(BuildContext context) {
    final authService = Provider.of<AuthService>(context);

    if (!authService.isAdmin) {
      return _buildAccessDeniedScreen();
    }

    return DefaultTabController(
      length: 8,  // تم التعديل: كانت 7 وأصبحت 8
      child: Scaffold(
        appBar: AppBar(
          title: const Text('لوحة تحكم الطلبات'),
          backgroundColor: Colors.amber.shade700,
          elevation: 0,
          centerTitle: true,
          actions: [
            IconButton(icon: const Icon(Icons.notification_add), onPressed: _testNotification, tooltip: 'اختبار إشعار'),
            StreamBuilder<List<DocumentSnapshot>>(
              stream: _getAdminNotificationsStream(),
              builder: (context, snapshot) {
                int notificationCount = 0;
                if (snapshot.hasData) {
                  notificationCount = snapshot.data!.where((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    return data['read'] == false;
                  }).length;
                }
                return Stack(
                  children: [
                    IconButton(icon: const Icon(Icons.notifications), onPressed: () => _showNotifications(context), tooltip: 'الإشعارات'),
                    if (notificationCount > 0)
                      Positioned(
                        right: 8,
                        top: 8,
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(10)),
                          constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                          child: Text(
                            notificationCount > 9 ? '9+' : '$notificationCount',
                            style: const TextStyle(color: Colors.white, fontSize: 10),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            IconButton(icon: const Icon(Icons.refresh), onPressed: () { setState(() {}); _loadStatistics(); }, tooltip: 'تحديث'),
          ],
          bottom: const TabBar(
            isScrollable: true,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            indicatorWeight: 3,
            labelStyle: TextStyle(fontWeight: FontWeight.bold),
            tabs: [
              Tab(icon: Icon(Icons.shopping_bag), text: 'جميع الطلبات'),
              Tab(icon: Icon(Icons.history), text: 'الملغية'),
              Tab(icon: Icon(Icons.delete_forever), text: 'الحسابات المحذوفة'),
              Tab(icon: Icon(Icons.person), text: 'المستخدمين'),
              Tab(icon: Icon(Icons.inventory), text: 'طلبات منتجات'),
              Tab(icon: Icon(Icons.rate_review), text: 'التقييمات'),
              Tab(icon: Icon(Icons.percent), text: 'الخصومات'),
              Tab(icon: Icon(Icons.timeline), text: 'إحصائيات زمنية'),  // تبويب جديد
            ],
          ),
        ),
        body: Container(
          color: Colors.grey.shade50,
          child: SafeArea(
            child: Column(
              children: [
                if (_errorMessage != null) _buildErrorMessage(),
                if (_indexError)
                  Container(
                    padding: const EdgeInsets.all(8),
                    margin: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: Colors.orange.shade50, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.orange)),
                    child: const Row(
                      children: [
                        Icon(Icons.info_outline, color: Colors.orange, size: 16),
                        SizedBox(width: 8),
                        Expanded(child: Text('جاري تحسين أداء النظام...', style: TextStyle(fontSize: 12, color: Colors.orange))),
                      ],
                    ),
                  ),
                _buildStatisticsCard(),
                const SizedBox(height: 8),
                Expanded(
                  child: TabBarView(
                    children: [
                      // جميع الطلبات
                      StreamBuilder<List<DocumentSnapshot>>(
                        stream: _getAllOrdersStream(),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return const Center(child: CircularProgressIndicator());
                          }
                          if (snapshot.hasError) {
                            return Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.error, size: 60, color: Colors.red),
                                  const SizedBox(height: 16),
                                  const Text('حدث خطأ في تحميل الطلبات'),
                                  const SizedBox(height: 8),
                                  ElevatedButton(onPressed: () => setState(() {}), child: const Text('إعادة المحاولة')),
                                ],
                              ),
                            );
                          }
                          final orders = snapshot.data ?? [];
                          if (orders.isEmpty) {
                            return Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.shopping_bag, size: 80, color: Colors.grey.shade300),
                                  const SizedBox(height: 16),
                                  const Text('لا توجد طلبات', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                                  const SizedBox(height: 8),
                                  const Text('لم يتم تقديم أي طلبات بعد', style: TextStyle(color: Colors.grey)),
                                ],
                              ),
                            );
                          }
                          return RefreshIndicator(
                            onRefresh: () async { setState(() {}); await _loadStatistics(); },
                            child: ListView.builder(
                              padding: const EdgeInsets.all(12),
                              itemCount: orders.length,
                              itemBuilder: (context, index) => _buildOrderCard(orders[index], context),
                            ),
                          );
                        },
                      ),
                      // الملغية
                      _buildCancelledOrdersTab(context),
                      // الحسابات المحذوفة
                      _buildDeletedUsersTab(context),
                      // المستخدمين
                      _buildUsersTab(context),
                      // طلبات منتجات
                      _buildProductRequestsTab(context),
                      // التقييمات
                      _buildFeedbackTab(context),
                      // الخصومات
                      _buildDiscountsTab(context),
                      // الإحصائيات الزمنية (جديد)
                      _buildTimeStatsTab(context),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}