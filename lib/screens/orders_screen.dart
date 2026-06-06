import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> with SingleTickerProviderStateMixin {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  late TabController _tabController;

  Map<String, bool> _orderLoadingStates = {};
  Map<String, bool> _orderPermissionCache = {};
  String? _errorMessage;
  bool _permissionError = false;
  bool _indexError = false;
  String? _indexErrorMessage;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // ------------------- دوال مساعدة (كما هي من الكود الأصلي) -------------------
  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'جديد':
      case 'new':
        return Colors.orange;
      case 'قيد التجهيز':
      case 'preparing':
        return Colors.blue;
      case 'في الطريق':
      case 'on the way':
        return Colors.purple;
      case 'مكتمل':
      case 'completed':
      case 'تم التسليم':
      case 'delivered':
        return Colors.green;
      case 'ملغي':
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  Future<void> _refreshOrders() async {
    setState(() {
      _errorMessage = null;
      _permissionError = false;
      _indexError = false;
      _indexErrorMessage = null;
      _orderPermissionCache.clear();
    });
  }

  Future<bool> _checkUserPermissions(String orderId) async {
    try {
      if (_orderPermissionCache.containsKey(orderId)) {
        return _orderPermissionCache[orderId]!;
      }

      final user = _auth.currentUser;
      if (user == null) {
        _orderPermissionCache[orderId] = false;
        return false;
      }

      final orderDoc = await _firestore.collection('orders').doc(orderId).get();
      if (!orderDoc.exists) {
        _orderPermissionCache[orderId] = false;
        return false;
      }

      final orderData = orderDoc.data() as Map<String, dynamic>;
      final String orderUserId = orderData['userid']?.toString() ?? '';

      final isOwner = orderUserId == user.uid;
      _orderPermissionCache[orderId] = isOwner;
      return isOwner;
    } catch (e) {
      print('❌ خطأ في التحقق من الصلاحيات: $e');
      _orderPermissionCache[orderId] = false;
      return false;
    }
  }

  Future<bool> _isAdmin() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return false;

      final userDoc = await _firestore.collection('users').doc(user.uid).get();
      if (!userDoc.exists) return false;

      final userData = userDoc.data() as Map<String, dynamic>;
      return userData['isAdmin'] == true;
    } catch (e) {
      print('❌ خطأ في التحقق من حالة الأدمن: $e');
      return false;
    }
  }

  Future<void> _cancelOrder(String orderId, BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('إلغاء الطلب'),
        content: const Text('هل أنت متأكد من إلغاء هذا الطلب؟\n\nسيتم إلغاء الطلب نهائياً ولا يمكن التراجع عن هذا الإجراء.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('تراجع'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('نعم، إلغاء الطلب'),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
          ),
        ],
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );

    if (confirmed != true) return;

    try {
      setState(() {
        _orderLoadingStates[orderId] = true;
      });

      final userId = _auth.currentUser?.uid;
      if (userId == null) {
        throw Exception('يجب تسجيل الدخول أولاً');
      }

      final hasPermission = await _checkUserPermissions(orderId);
      if (!hasPermission) {
        throw Exception('غير مصرح لك بإلغاء هذا الطلب');
      }

      final orderDoc = await _firestore.collection('orders').doc(orderId).get();

      if (!orderDoc.exists) {
        throw Exception('الطلب غير موجود في النظام');
      }

      final orderData = orderDoc.data() as Map<String, dynamic>;

      final String currentStatus = orderData['status']?.toString() ?? 'جديد';
      final lowerStatus = currentStatus.toLowerCase();

      if (lowerStatus != 'جديد' && lowerStatus != 'new') {
        if (lowerStatus.contains('في الطريق') || lowerStatus.contains('on the way')) {
          final proceed = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('تحذير'),
              content: const Text('هذا الطلب قيد التوصيل. هل تريد حقاً إلغاءه؟\n\nقد تكون هناك رسوم إلغاء.'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('إلغاء'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('نعم، إلغاء'),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                ),
              ],
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          );

          if (proceed != true) {
            setState(() {
              _orderLoadingStates.remove(orderId);
            });
            return;
          }
        } else if (lowerStatus.contains('ملغي') ||
            lowerStatus.contains('cancelled') ||
            lowerStatus.contains('مكتمل') ||
            lowerStatus.contains('completed') ||
            lowerStatus.contains('تم التسليم') ||
            lowerStatus.contains('delivered')) {
          throw Exception('لا يمكن إلغاء الطلب في هذه الحالة ($currentStatus)');
        }
      }

      final double total = (orderData['total'] ?? 0).toDouble();
      final String userid = orderData['userid']?.toString() ?? '';

      await _firestore.collection('orders').doc(orderId).update({
        'status': 'ملغي',
        'cancelledReason': 'تم الإلغاء من قبل المستخدم',
        'cancelledAt': FieldValue.serverTimestamp(),
        'total': total,
        'userid': userid,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      await _addAdminNotification(orderId, orderData, userId);

      _orderPermissionCache.remove(orderId);

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '✅ تم إلغاء طلبك بنجاح',
                    style: TextStyle(fontSize: 14),
                  ),
                ),
              ],
            ),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 3),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } catch (error) {
      print('❌ خطأ في إلغاء الطلب: $error');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.error, color: Colors.white),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('❌ ${error.toString().replaceFirst('Exception: ', '')}'),
                ),
              ],
            ),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _orderLoadingStates.remove(orderId);
        });
      }
    }
  }

  Future<void> _addAdminNotification(String orderId, Map<String, dynamic> orderData, String userId) async {
    try {
      final userName = orderData['userName']?.toString() ?? 'مستخدم';
      final userPhone = orderData['userPhone']?.toString() ?? 'بدون رقم';
      final total = (orderData['total'] ?? 0).toDouble();

      final user = _auth.currentUser;
      if (user == null) {
        print('⚠️ المستخدم غير مسجل، لا يمكن إرسال إشعار');
        return;
      }

      await _firestore.collection('admin_notifications').add({
        'type': 'order_cancelled',
        'orderId': orderId,
        'userid': userId,
        'userName': userName,
        'userPhone': userPhone,
        'message': 'قام المستخدم $userName بإلغاء الطلب #${orderId.substring(0, 8)}',
        'details': 'المبلغ: ${total.toStringAsFixed(2)} ج.م - الهاتف: $userPhone',
        'read': false,
        'createdAt': FieldValue.serverTimestamp(),
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      });

      print('📢 تم إرسال إشعار للمشرف عن إلغاء الطلب $orderId');
    } catch (e) {
      print('⚠️ خطأ في إرسال إشعار للمشرف: $e');
    }
  }

  Future<void> _editOrder(String orderId, BuildContext context) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) {
        throw Exception('يجب تسجيل الدخول أولاً');
      }

      final hasPermission = await _checkUserPermissions(orderId);
      if (!hasPermission) {
        throw Exception('غير مصرح لك بتعديل هذا الطلب');
      }

      final orderDoc = await _firestore.collection('orders').doc(orderId).get();
      if (!orderDoc.exists) {
        throw Exception('الطلب غير موجود');
      }

      final orderData = orderDoc.data() as Map<String, dynamic>;
      final String currentStatus = orderData['status']?.toString() ?? 'جديد';

      if (currentStatus != 'جديد' && currentStatus != 'new') {
        throw Exception('لا يمكن تعديل الطلب في هذه الحالة ($currentStatus)');
      }

      final updatedData = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (context) => EditOrderDialog(orderData: orderData),
      );

      if (updatedData != null) {
        setState(() {
          _orderLoadingStates[orderId] = true;
        });

        final double total = (orderData['total'] ?? 0).toDouble();
        final String userid = orderData['userid']?.toString() ?? '';
        final String status = orderData['status']?.toString() ?? 'جديد';

        await _firestore.collection('orders').doc(orderId).update({
          ...updatedData,
          'total': total,
          'userid': userid,
          'status': status,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        _orderPermissionCache.remove(orderId);

        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('✅ تم تحديث الطلب بنجاح'),
              backgroundColor: Colors.green,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
            ),
          );
        }
      }
    } catch (error) {
      print('❌ خطأ في تعديل الطلب: $error');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ ${error.toString()}'),
            backgroundColor: Colors.red,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _orderLoadingStates.remove(orderId);
        });
      }
    }
  }

  Stream<List<DocumentSnapshot>> _getActiveOrdersStream() {
    final user = _auth.currentUser;
    if (user == null) {
      return Stream.value([]);
    }

    return _firestore
        .collection('orders')
        .where('userid', isEqualTo: user.uid)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.where((doc) {
              final data = doc.data() as Map<String, dynamic>;
              final status = data['status']?.toString() ?? '';
              final lowerStatus = status.toLowerCase();
              return !lowerStatus.contains('ملغي') && !lowerStatus.contains('cancelled');
            }).toList())
        .handleError((error) {
          print('❌ خطأ في استعلام الطلبات النشطة: $error');

          if (error.toString().contains('permission-denied')) {
            setState(() {
              _permissionError = true;
              _errorMessage = 'لا تملك الصلاحية لعرض الطلبات. يرجى التأكد من تسجيل الدخول.';
            });
          } else if (error.toString().contains('index') ||
              error.toString().contains('unindexed') ||
              error.toString().contains('failed_precondition')) {
            setState(() {
              _indexError = true;
              _indexErrorMessage = 'جاري تحسين أداء النظام...';
            });
            print('⚠️ تحذير: استعلام بدون فهرس كامل. قد يؤثر على الأداء.');

            return _firestore
                .collection('orders')
                .where('userid', isEqualTo: user.uid)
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

  Stream<List<DocumentSnapshot>> _getCancelledOrdersStream() {
    final user = _auth.currentUser;
    if (user == null) {
      return Stream.value([]);
    }

    return _firestore
        .collection('orders')
        .where('userid', isEqualTo: user.uid)
        .where('status', whereIn: ['ملغي', 'cancelled'])
        .orderBy('cancelledAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs)
        .handleError((error) {
          print('❌ خطأ في استعلام الطلبات الملغية: $error');

          if (error.toString().contains('permission_denied')) {
            setState(() {
              _permissionError = true;
            });
          } else if (error.toString().contains('index') ||
              error.toString().contains('unindexed') ||
              error.toString().contains('failed_precondition')) {
            setState(() {
              _indexError = true;
              _indexErrorMessage = 'جاري تحسين أداء النظام...';
            });
            print('⚠️ جرب استعلام أبسط للطلبات الملغية...');

            return _firestore
                .collection('orders')
                .where('userid', isEqualTo: user.uid)
                .snapshots()
                .map((snapshot) {
                  final docs = snapshot.docs;
                  final cancelledDocs = docs.where((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    final status = data['status']?.toString()?.toLowerCase() ?? '';
                    return status.contains('ملغي') || status.contains('cancelled');
                  }).toList();

                  cancelledDocs.sort((a, b) {
                    final aData = a.data() as Map<String, dynamic>;
                    final bData = b.data() as Map<String, dynamic>;
                    final aCancelled = aData['cancelledAt'] as Timestamp?;
                    final bCancelled = bData['cancelledAt'] as Timestamp?;

                    if (aCancelled == null && bCancelled == null) return 0;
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

  // ======================= التخطيط الرئيسي المتجاوب =======================
  @override
  Widget build(BuildContext context) {
    final user = _auth.currentUser;

    if (user == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('طلباتي'),
          backgroundColor: Colors.amber[700],
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.person_off, size: 80, color: Colors.grey),
              const SizedBox(height: 20),
              const Text('يرجى تسجيل الدخول لعرض الطلبات',
                  style: TextStyle(fontSize: 18)),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                },
                child: const Text('تسجيل الدخول'),
              ),
            ],
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWeb = constraints.maxWidth > 800;

        return Scaffold(
          appBar: AppBar(
            title: const Text('طلباتي'),
            backgroundColor: Colors.amber[700],
            bottom: isWeb
                ? null // لا يوجد TabBar في AppBar على الويب
                : TabBar(
                    controller: _tabController,
                    tabs: const [
                      Tab(icon: Icon(Icons.shopping_bag), text: 'الطلبات النشطة'),
                      Tab(icon: Icon(Icons.history), text: 'سجل الإلغاءات'),
                    ],
                  ),
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(10)),
            ),
          ),
          body: isWeb ? _buildWebLayout() : _buildMobileLayout(),
        );
      },
    );
  }

  // ======================= تخطيط الموبايل =======================
  Widget _buildMobileLayout() {
    return Column(
      children: [
        // محتوى TabBarView (يظهر أسفل AppBar مباشرة)
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildActiveOrdersContent(),
              _buildCancelledOrdersContent(),
            ],
          ),
        ),
      ],
    );
  }

  // ======================= تخطيط الويب =======================
  Widget _buildWebLayout() {
    return Row(
      children: [
        // الشريط الجانبي
        _buildSidebar(),
        // المحتوى الرئيسي
        Expanded(
          child: Column(
            children: [
              // TabBar في الأعلى (لأن AppBar لا يحتوي عليه)
              Container(
                color: Colors.grey[50],
                child: TabBar(
                  controller: _tabController,
                  tabs: const [
                    Tab(icon: Icon(Icons.shopping_bag), text: 'الطلبات النشطة'),
                    Tab(icon: Icon(Icons.history), text: 'سجل الإلغاءات'),
                  ],
                  indicatorColor: Colors.amber[700],
                  labelColor: Colors.amber[700],
                  unselectedLabelColor: Colors.grey,
                ),
              ),
              // محتوى TabBarView
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildActiveOrdersContent(),
                    _buildCancelledOrdersContent(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ======================= الشريط الجانبي للويب =======================
  Widget _buildSidebar() {
    final user = _auth.currentUser;
    return Container(
      width: 260,
      color: Colors.grey[50],
      child: Column(
        children: [
          const SizedBox(height: 30),
          CircleAvatar(
            radius: 40,
            backgroundColor: Colors.amber[100],
            child: Icon(Icons.receipt, size: 40, color: Colors.amber[700]),
          ),
          const SizedBox(height: 10),
          Text(
            user?.displayName ?? user?.email?.split('@').first ?? 'مستخدم',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Text(
            'إدارة طلباتك بسهولة',
            style: TextStyle(fontSize: 14, color: Colors.grey[600]),
          ),
          const SizedBox(height: 30),
          const Divider(thickness: 1, indent: 20, endIndent: 20),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                _buildSidebarItem(
                  icon: Icons.info,
                  text: 'يمكنك إلغاء الطلبات الجديدة فقط',
                ),
                const SizedBox(height: 10),
                _buildSidebarItem(
                  icon: Icons.edit,
                  text: 'تعديل الطلبات متاح للحالات الجديدة',
                ),
                const SizedBox(height: 10),
                _buildSidebarItem(
                  icon: Icons.support_agent,
                  text: 'للاستفسار تواصل مع خدمة العملاء',
                ),
              ],
            ),
          ),
          const Spacer(),
          ListTile(
            leading: const Icon(Icons.arrow_back),
            title: const Text('العودة للرئيسية'),
            onTap: () => Navigator.pop(context),
          ),
          ListTile(
            leading: const Icon(Icons.help),
            title: const Text('مساعدة'),
            onTap: () {
              // يمكن توجيه المستخدم لشاشة المساعدة
              // Navigator.pushNamed(context, '/help');
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSidebarItem({required IconData icon, required String text}) {
    return Row(
      children: [
        Icon(icon, size: 18, color: Colors.amber[700]),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 13),
          ),
        ),
      ],
    );
  }

  // ======================= محتوى التبويبات (مشترك بين الويب والموبايل) =======================
  Widget _buildActiveOrdersContent() {
    return RefreshIndicator(
      onRefresh: _refreshOrders,
      child: Column(
        children: [
          if (_indexError || _permissionError || _errorMessage != null)
            _buildErrorWarning(),
          Expanded(
            child: StreamBuilder<List<DocumentSnapshot>>(
              stream: _getActiveOrdersStream(),
              builder: (context, snapshot) {
                return _buildOrdersList(snapshot, false);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCancelledOrdersContent() {
    return RefreshIndicator(
      onRefresh: _refreshOrders,
      child: Column(
        children: [
          if (_indexError || _permissionError)
            _buildErrorWarning(),
          Expanded(
            child: StreamBuilder<List<DocumentSnapshot>>(
              stream: _getCancelledOrdersStream(),
              builder: (context, snapshot) {
                return _buildOrdersList(snapshot, true);
              },
            ),
          ),
        ],
      ),
    );
  }

  // ======================= باقي الدوال (كما هي من الكود الأصلي) =======================
  Widget _buildErrorWarning() {
    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: _permissionError ? Colors.red[50] : 
               _indexError ? Colors.orange[50] : Colors.blue[50],
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: _permissionError ? Colors.red : 
                 _indexError ? Colors.orange : Colors.blue,
        ),
      ),
      child: Row(
        children: [
          Icon(
            _permissionError ? Icons.error : 
            _indexError ? Icons.warning : Icons.info_outline,
            color: _permissionError ? Colors.red : 
                   _indexError ? Colors.orange : Colors.blue,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _permissionError ? 'خطأ في الصلاحيات' : 
                  _indexError ? 'تنبيه' : 'معلومة',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: _permissionError ? Colors.red : 
                           _indexError ? Colors.orange : Colors.blue,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _errorMessage ?? 
                  _indexErrorMessage ??
                  (_permissionError 
                    ? 'لا تملك الصلاحية لعرض الطلبات. يرجى التأكد من تسجيل الدخول.'
                    : 'يجب تفعيل الأذونات في قاعدة البيانات'),
                  style: TextStyle(
                    fontSize: 12,
                    color: _permissionError ? Colors.red[700] : 
                           _indexError ? Colors.orange[700] : Colors.blue[700],
                  ),
                ),
                if (_indexError) ...[
                  const SizedBox(height: 8),
                  const Text(
                    'قد يستغرق إنشاء الفهارس الجديدة بضع دقائق.',
                    style: TextStyle(fontSize: 10, color: Colors.grey),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.refresh, size: 20),
            onPressed: _refreshOrders,
          ),
        ],
      ),
    );
  }

  Widget _buildOrdersList(AsyncSnapshot<List<DocumentSnapshot>> snapshot, bool isCancelled) {
    if (snapshot.hasError) {
      final error = snapshot.error.toString();
      bool isPermissionError = error.contains('permission_denied');
      bool isIndexError = error.contains('index') || 
                          error.contains('unindexed') || 
                          error.contains('failed_precondition');

      if (isPermissionError) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.lock_outline, size: 80, color: Colors.red),
              const SizedBox(height: 20),
              const Text(
                'خطأ في الصلاحيات',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.red,
                ),
              ),
              const SizedBox(height: 10),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  'لا تملك الصلاحية لعرض الطلبات.\nيرجى التواصل مع المسؤول لتفعيل الأذونات.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey),
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _refreshOrders,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text('إعادة المحاولة'),
              ),
            ],
          ),
        );
      }

      if (isIndexError) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.build, size: 80, color: Colors.orange),
              const SizedBox(height: 20),
              const Text(
                'تحسين الأداء',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.orange,
                ),
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  'جاري تحسين أداء النظام...\n\n$error',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _refreshOrders,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text('إعادة المحاولة'),
              ),
            ],
          ),
        );
      }

      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 60, color: Colors.red),
            const SizedBox(height: 20),
            const Text(
              'حدث خطأ في تحميل الطلبات',
              style: TextStyle(
                fontSize: 16,
                color: Colors.red,
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                error.length > 100 ? '${error.substring(0, 100)}...' : error,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _refreshOrders,
              style: ElevatedButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      );
    }

    if (snapshot.connectionState == ConnectionState.waiting) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('جاري تحميل الطلبات...'),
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
            Icon(
              isCancelled ? Icons.history_toggle_off : Icons.shopping_bag_outlined,
              size: 80, 
              color: Colors.grey[300]
            ),
            const SizedBox(height: 20),
            Text(
              isCancelled ? 'لا توجد طلبات ملغية' : 'لا توجد طلبات نشطة',
              style: const TextStyle(
                fontSize: 18, 
                fontWeight: FontWeight.bold
              ),
            ),
            const SizedBox(height: 10),
            Text(
              isCancelled 
                ? 'لم تقم بإلغاء أي طلبات سابقة'
                : 'قم بتقديم طلبك الأول!',
              style: const TextStyle(color: Colors.grey),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: orders.length,
      itemBuilder: (context, index) {
        final doc = orders[index];
        final data = doc.data() as Map<String, dynamic>;

        final String orderId = doc.id;
        final double total = (data['total'] ?? 0).toDouble();
        final String status = data['status']?.toString() ?? 'جديد';
        final Timestamp? createdAt = data['createdAt'];
        final List items = data['items'] ?? [];
        final bool adminConfirmed = data['adminConfirmed'] == true;
        final String? address = data['address']?.toString();
        final String? userPhone = data['userPhone']?.toString();
        final Timestamp? cancelledAt = data['cancelledAt'];
        final String? cancelledReason = data['cancelledReason']?.toString();

        final bool isLoading = _orderLoadingStates[orderId] ?? false;
        final String lowerStatus = status.toLowerCase();

        bool canCancel = false;
        bool canEdit = false;

        if (!isLoading && !isCancelled) {
          if (lowerStatus == 'جديد' || 
              lowerStatus == 'new' ||
              lowerStatus == 'معلق' ||
              lowerStatus == 'قيد التجهيز' ||
              lowerStatus == 'preparing' ||
              lowerStatus.contains('في الطريق') ||
              lowerStatus.contains('on the way')) {
            canCancel = true;
          }

          if (lowerStatus == 'جديد' || lowerStatus == 'new') {
            canEdit = true;
          }
        }

        return Card(
          elevation: 3,
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'طلب #${orderId.substring(0, min(8, orderId.length))}',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey,
                            ),
                          ),
                          if (createdAt != null && !isCancelled)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                DateFormat('yyyy-MM-dd HH:mm')
                                    .format(createdAt.toDate()),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey,
                                ),
                              ),
                            ),
                          if (isCancelled && createdAt != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                'تاريخ الطلب: ${DateFormat('yyyy-MM-dd HH:mm').format(createdAt.toDate())}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey,
                                ),
                              ),
                            ),
                          if (isCancelled && cancelledAt != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                'تاريخ الإلغاء: ${DateFormat('yyyy-MM-dd HH:mm').format(cancelledAt.toDate())}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.red,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        if (adminConfirmed && !isCancelled)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            margin: const EdgeInsets.only(bottom: 4),
                            decoration: BoxDecoration(
                              color: Colors.green[50],
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.green),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.verified,
                                    size: 14, color: Colors.green),
                                const SizedBox(width: 4),
                                const Text(
                                  'تم التأكيد',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.green,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: _getStatusColor(status).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _getStatusColor(status).withOpacity(0.3),
                            ),
                          ),
                          child: Text(
                            status,
                            style: TextStyle(
                              fontSize: 13,
                              color: _getStatusColor(status),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                Row(
                  children: [
                    Icon(Icons.attach_money,
                        size: 18, color: Colors.amber[700]),
                    const SizedBox(width: 6),
                    Text(
                      'الإجمالي: ${total.toStringAsFixed(2)} ج.م',
                      style: TextStyle(
                        color: Colors.amber[800],
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),

                if (address != null && address.isNotEmpty)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.location_on, size: 16, color: Colors.blue),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              address,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),

                if (userPhone != null && userPhone.isNotEmpty)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.phone, size: 16, color: Colors.green),
                          const SizedBox(width: 6),
                          Text(
                            userPhone,
                            style: const TextStyle(fontSize: 13),
                          ),
                        ],
                      ),
                    ],
                  ),

                if (isCancelled && cancelledReason != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red[50],
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.red.withOpacity(0.2)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.info_outline, color: Colors.red, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'سبب الإلغاء: $cancelledReason',
                            style: const TextStyle(
                              color: Colors.red,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                if (items.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    isCancelled ? 'المنتجات التي تم إلغاؤها:' : 'المنتجات:',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  ...items.asMap().entries.map((entry) {
                    final item = entry.value as Map<String, dynamic>;
                    final name = item['name']?.toString() ?? 'منتج';
                    final quantity = item['quantity'] ?? 1;
                    final price = (item['price'] ?? 0).toDouble();
                    final totalItem = quantity * price;

                    return Padding(
                      padding: const EdgeInsets.only(left: 8, bottom: 4),
                      child: Row(
                        children: [
                          Text('• ',
                              style: TextStyle(color: Colors.amber[700])),
                          Expanded(
                            child: Text(isCancelled 
                              ? '$name × $quantity'
                              : '$name × $quantity = ${totalItem.toStringAsFixed(2)} ج.م'
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ],

                if (canEdit || canCancel) ...[
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      if (canEdit)
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.edit, size: 18),
                            label: const Text('تعديل الطلب'),
                            onPressed: () => _editOrder(orderId, context),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.blue,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ),

                      if (canEdit && canCancel) const SizedBox(width: 8),

                      if (canCancel)
                        Expanded(
                          child: ElevatedButton.icon(
                            icon: isLoading
                                ? SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.cancel, size: 18),
                            label:
                                Text(isLoading ? 'جاري الإلغاء...' : 'إلغاء الطلب'),
                            onPressed: isLoading
                                ? null
                                : () => _cancelOrder(orderId, context),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red[50],
                              foregroundColor: Colors.red,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                                side: BorderSide(
                                    color: Colors.red.withOpacity(0.3)),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  int min(int a, int b) => a < b ? a : b;
}

// ======================= EditOrderDialog (بدون تغيير) =======================
class EditOrderDialog extends StatefulWidget {
  final Map<String, dynamic> orderData;

  const EditOrderDialog({super.key, required this.orderData});

  @override
  State<EditOrderDialog> createState() => _EditOrderDialogState();
}

class _EditOrderDialogState extends State<EditOrderDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _addressController;
  late TextEditingController _phoneController;
  late TextEditingController _notesController;

  @override
  void initState() {
    super.initState();
    _addressController = TextEditingController(
      text: widget.orderData['address']?.toString() ?? ''
    );
    _phoneController = TextEditingController(
      text: widget.orderData['userPhone']?.toString() ?? ''
    );
    _notesController = TextEditingController(
      text: widget.orderData['notes']?.toString() ?? ''
    );
  }

  @override
  void dispose() {
    _addressController.dispose();
    _phoneController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.edit, color: Colors.blue),
          SizedBox(width: 8),
          Text('تعديل الطلب'),
        ],
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('العنوان:', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              TextFormField(
                controller: _addressController,
                decoration: InputDecoration(
                  hintText: 'أدخل العنوان الجديد',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
                maxLines: 3,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'الرجاء إدخال العنوان';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 16),

              const Text('رقم الهاتف:', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              TextFormField(
                controller: _phoneController,
                decoration: InputDecoration(
                  hintText: 'أدخل رقم الهاتف الجديد',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
                keyboardType: TextInputType.phone,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'الرجاء إدخال رقم الهاتف';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 16),

              const Text('ملاحظات إضافية:', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              TextFormField(
                controller: _notesController,
                decoration: InputDecoration(
                  hintText: 'ملاحظات إضافية (اختياري)',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
                maxLines: 3,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        ElevatedButton(
          onPressed: () {
            if (_formKey.currentState!.validate()) {
              final updatedData = {
                'address': _addressController.text,
                'userPhone': _phoneController.text,
                if (_notesController.text.isNotEmpty)
                  'notes': _notesController.text,
              };
              Navigator.pop(context, updatedData);
            }
          },
          style: ElevatedButton.styleFrom(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          child: const Text('حفظ التعديلات'),
        ),
      ],
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    );
  }
}