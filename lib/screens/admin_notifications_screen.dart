// lib/screens/admin_notifications_screen.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

// صفحة عرض تفاصيل طلب واحد للأدمن
class AdminOrderDetailPage extends StatelessWidget {
  final String orderId;
  const AdminOrderDetailPage({Key? key, required this.orderId})
      : super(key: key);

  Color _getStatusColor(String status) {
    switch (status) {
      case 'جديد':
        return Colors.blue;
      case 'قيد التجهيز':
        return Colors.orange;
      case 'في الطريق':
        return Colors.purple;
      case 'تم التسليم':
      case 'مكتمل':
        return Colors.green;
      case 'ملغي':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  Future<void> _updateStatus(
      BuildContext context, String orderId, String newStatus) async {
    try {
      await FirebaseFirestore.instance
          .collection('orders')
          .doc(orderId)
          .update({
        'status': newStatus,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ تم تحديث الحالة إلى: $newStatus'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('❌ خطأ: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        title: Text(
          'طلب #${orderId.substring(0, 8).toUpperCase()}',
          style: const TextStyle(
              fontWeight: FontWeight.bold, color: Colors.white),
        ),
        backgroundColor: Colors.amber.shade700,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('orders')
            .doc(orderId)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
                child: CircularProgressIndicator(color: Colors.amber));
          }
          if (!snapshot.hasData || !snapshot.data!.exists) {
            return const Center(child: Text('الطلب غير موجود'));
          }

          final data = snapshot.data!.data() as Map<String, dynamic>;
          final String status = data['status']?.toString() ?? 'جديد';
          final String userName =
              data['userName']?.toString() ?? 'عميل';
          final String userPhone =
              data['userPhone']?.toString() ?? 'غير متاح';
          final String userEmail =
              data['userEmail']?.toString() ?? '';
          final String address =
              data['address']?.toString() ?? 'غير محدد';
          final String governorate =
              data['governorate']?.toString() ?? '';
          final num total = data['total'] ?? 0;
          final num shippingCost = data['shippingCost'] ?? 0;
          final List items = data['items'] ?? [];
          final Timestamp? createdAt = data['createdAt'];
          final String paymentMethod =
              data['paymentMethod'] == 'cash' ? '💵 نقدي عند الاستلام' : data['paymentMethod'] ?? '';

          final List<String> allStatuses = [
            'جديد',
            'قيد التجهيز',
            'في الطريق',
            'تم التسليم',
            'مكتمل',
            'ملغي'
          ];

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // حالة الطلب
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _getStatusColor(status).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: _getStatusColor(status).withOpacity(0.4)),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: _getStatusColor(status),
                      radius: 22,
                      child: const Icon(Icons.receipt_long,
                          color: Colors.white, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'حالة الطلب: $status',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: _getStatusColor(status),
                            ),
                          ),
                          if (createdAt != null)
                            Text(
                              DateFormat('yyyy/MM/dd - hh:mm a')
                                  .format(createdAt.toDate()),
                              style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade600),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // معلومات العميل
              _buildCard(
                title: '👤 معلومات العميل',
                child: Column(
                  children: [
                    _infoRow(Icons.person, 'الاسم', userName),
                    const Divider(height: 1),
                    _infoRow(Icons.phone, 'الموبايل', userPhone,
                        valueColor: Colors.green.shade700,
                        bold: true),
                    if (userEmail.isNotEmpty) ...[
                      const Divider(height: 1),
                      _infoRow(Icons.email, 'البريد', userEmail),
                    ],
                    const Divider(height: 1),
                    _infoRow(Icons.location_on, 'العنوان',
                        '$address${governorate.isNotEmpty ? ' - $governorate' : ''}'),
                    const Divider(height: 1),
                    _infoRow(
                        Icons.payment, 'الدفع', paymentMethod),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // المنتجات
              _buildCard(
                title: '🛍️ المنتجات (${items.length})',
                child: Column(
                  children: [
                    ...items.asMap().entries.map((entry) {
                      final item =
                          entry.value as Map<String, dynamic>;
                      final itemName =
                          item['name']?.toString() ?? 'منتج';
                      final itemQty = item['quantity'] ?? 1;
                      final itemPrice =
                          (item['price'] as num?)?.toDouble() ?? 0;
                      return Padding(
                        padding: const EdgeInsets.symmetric(
                            vertical: 8),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: Colors.amber.shade50,
                                borderRadius:
                                    BorderRadius.circular(8),
                              ),
                              child: Center(
                                child: Text(
                                  '$itemQty',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.amber.shade700,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(itemName,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w500)),
                            ),
                            Text(
                              '${(itemPrice * itemQty).toStringAsFixed(2)} ج.م',
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                    const Divider(),
                    Row(
                      mainAxisAlignment:
                          MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('الشحن:'),
                        Text(
                          shippingCost == 0
                              ? 'مجاني 🎉'
                              : '${shippingCost.toStringAsFixed(2)} ج.م',
                          style: TextStyle(
                            color: shippingCost == 0
                                ? Colors.green
                                : Colors.black,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment:
                          MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'الإجمالي:',
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16),
                        ),
                        Text(
                          '${total.toStringAsFixed(2)} ج.م',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                            color: Colors.amber.shade700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // تحديث الحالة
              _buildCard(
                title: '🔄 تحديث الحالة',
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: allStatuses.map((s) {
                    final isCurrentStatus = s == status;
                    return GestureDetector(
                      onTap: isCurrentStatus
                          ? null
                          : () => _updateStatus(context, orderId, s),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: isCurrentStatus
                              ? _getStatusColor(s)
                              : _getStatusColor(s).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                              color: _getStatusColor(s)
                                  .withOpacity(0.5)),
                        ),
                        child: Text(
                          s,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: isCurrentStatus
                                ? Colors.white
                                : _getStatusColor(s),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCard({required String title, required Widget child}) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(
                    fontWeight: FontWeight.bold, fontSize: 15)),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value,
      {Color? valueColor, bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.grey.shade500),
          const SizedBox(width: 10),
          Text('$label: ',
              style: TextStyle(
                  color: Colors.grey.shade600, fontSize: 13)),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 14,
                fontWeight:
                    bold ? FontWeight.bold : FontWeight.normal,
                color: valueColor ?? Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }
}


class AdminNotificationsScreen extends StatelessWidget {
  const AdminNotificationsScreen({Key? key}) : super(key: key);

  Future<void> _markAllAsRead() async {
    final snapshot = await FirebaseFirestore.instance
        .collection('admin_notifications')
        .where('isRead', isEqualTo: false)
        .get();

    final batch = FirebaseFirestore.instance.batch();
    for (final doc in snapshot.docs) {
      batch.update(doc.reference, {'isRead': true});
    }
    await batch.commit();
  }

  Future<void> _markAsRead(String docId) async {
    await FirebaseFirestore.instance
        .collection('admin_notifications')
        .doc(docId)
        .update({'isRead': true});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        title: const Text(
          'الإشعارات',
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        backgroundColor: Colors.amber.shade700,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          TextButton.icon(
            onPressed: _markAllAsRead,
            icon: const Icon(Icons.done_all, color: Colors.white, size: 18),
            label: const Text(
              'تعليم الكل مقروء',
              style: TextStyle(color: Colors.white, fontSize: 13),
            ),
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('admin_notifications')
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Colors.amber),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, size: 60, color: Colors.red),
                  const SizedBox(height: 12),
                  Text(
                    'حدث خطأ في تحميل الإشعارات',
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                ],
              ),
            );
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      color: Colors.amber.shade50,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.notifications_none,
                      size: 55,
                      color: Colors.amber.shade300,
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'لا توجد إشعارات',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'ستظهر هنا إشعارات الطلبات الجديدة',
                    style: TextStyle(color: Colors.grey.shade500, fontSize: 14),
                  ),
                ],
              ),
            );
          }

          final notifications = snapshot.data!.docs;
          final unreadCount =
              notifications.where((n) => (n.data() as Map)['isRead'] != true).length;

          return Column(
            children: [
              // شريط الملخص
              if (unreadCount > 0)
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  color: Colors.amber.shade700,
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '$unreadCount',
                          style: TextStyle(
                            color: Colors.amber.shade700,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        unreadCount == 1
                            ? 'إشعار غير مقروء'
                            : 'إشعارات غير مقروءة',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),

              // قائمة الإشعارات
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: notifications.length,
                  itemBuilder: (context, index) {
                    final doc = notifications[index];
                    final data = doc.data() as Map<String, dynamic>;
                    final bool isRead = data['isRead'] == true;
                    final String userName =
                        data['userName']?.toString() ?? 'عميل';
                    final String userPhone =
                        data['userPhone']?.toString() ?? 'غير متاح';
                    final String userEmail =
                        data['userEmail']?.toString() ?? '';
                    final String orderId =
                        data['orderId']?.toString() ?? '';
                    final num totalAmount = data['totalAmount'] ?? 0;
                    final int itemsCount = data['itemsCount'] ?? 0;
                    final Timestamp? createdAt = data['createdAt'];

                    String timeText = '';
                    if (createdAt != null) {
                      final dt = createdAt.toDate();
                      final now = DateTime.now();
                      final diff = now.difference(dt);
                      if (diff.inMinutes < 1) {
                        timeText = 'الآن';
                      } else if (diff.inMinutes < 60) {
                        timeText = 'منذ ${diff.inMinutes} دقيقة';
                      } else if (diff.inHours < 24) {
                        timeText = 'منذ ${diff.inHours} ساعة';
                      } else {
                        timeText =
                            DateFormat('yyyy/MM/dd - hh:mm a').format(dt);
                      }
                    }

                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: isRead ? Colors.white : Colors.amber.shade50,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isRead
                              ? Colors.grey.shade200
                              : Colors.amber.shade300,
                          width: isRead ? 1 : 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: isRead
                                ? Colors.grey.shade100
                                : Colors.amber.shade100,
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () async {
                          // تعليم الإشعار مقروء
                          if (!isRead) {
                            await _markAsRead(doc.id);
                          }
                          // الانتقال لتفاصيل الطلب
                          if (context.mounted && orderId.isNotEmpty) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => AdminOrderDetailPage(
                                  orderId: orderId,
                                ),
                              ),
                            );
                          }
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // أيقونة الإشعار
                              Container(
                                width: 50,
                                height: 50,
                                decoration: BoxDecoration(
                                  color: isRead
                                      ? Colors.grey.shade100
                                      : Colors.amber.shade100,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.shopping_bag,
                                  color: isRead
                                      ? Colors.grey.shade500
                                      : Colors.amber.shade700,
                                  size: 26,
                                ),
                              ),
                              const SizedBox(width: 12),

                              // محتوى الإشعار
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // السطر الأول: الاسم + الحالة
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            '🛍️ طلب جديد من $userName',
                                            style: TextStyle(
                                              fontWeight: isRead
                                                  ? FontWeight.w500
                                                  : FontWeight.bold,
                                              fontSize: 15,
                                              color: Colors.black87,
                                            ),
                                          ),
                                        ),
                                        if (!isRead)
                                          Container(
                                            width: 10,
                                            height: 10,
                                            decoration: const BoxDecoration(
                                              color: Colors.amber,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),

                                    // رقم الموبايل
                                    Row(
                                      children: [
                                        Icon(Icons.phone,
                                            size: 14,
                                            color: Colors.green.shade600),
                                        const SizedBox(width: 4),
                                        Text(
                                          userPhone,
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: Colors.green.shade700,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),

                                    // البريد الإلكتروني (اختياري)
                                    if (userEmail.isNotEmpty)
                                      Row(
                                        children: [
                                          Icon(Icons.email,
                                              size: 13,
                                              color: Colors.grey.shade500),
                                          const SizedBox(width: 4),
                                          Expanded(
                                            child: Text(
                                              userEmail,
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.grey.shade600,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                    const SizedBox(height: 6),

                                    // الإجمالي وعدد المنتجات
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: Colors.green.shade50,
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            '${totalAmount.toStringAsFixed(2)} ج.م',
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.green.shade700,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          '$itemsCount منتج',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey.shade600,
                                          ),
                                        ),
                                        const Spacer(),
                                        // الوقت
                                        Text(
                                          timeText,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey.shade400,
                                          ),
                                        ),
                                      ],
                                    ),

                                    // زر فتح الطلب
                                    const SizedBox(height: 8),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        TextButton.icon(
                                          onPressed: () async {
                                            if (!isRead) {
                                              await _markAsRead(doc.id);
                                            }
                                            if (context.mounted &&
                                                orderId.isNotEmpty) {
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (_) =>
                                                      AdminOrderDetailPage(
                                                    orderId: orderId,
                                                  ),
                                                ),
                                              );
                                            }
                                          },
                                          icon: const Icon(
                                              Icons.open_in_new,
                                              size: 14),
                                          label: const Text(
                                            'فتح الطلب',
                                            style: TextStyle(fontSize: 12),
                                          ),
                                          style: TextButton.styleFrom(
                                            foregroundColor:
                                                Colors.amber.shade700,
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 4),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
