// lib/screens/admin_screen.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../services/auth_service.dart';
import 'admin_orders_screen.dart';
import 'admin_notifications_screen.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({Key? key}) : super(key: key);

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  int _selectedTab = 0;
  late final List<Widget> _adminTabs;

  @override
  void initState() {
    super.initState();
    _adminTabs = [
      const AdminOrdersScreen(),
      const AdminProductsScreen(),
      const AdminUsersScreen(),
      const AdminStatisticsScreen(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final authService = Provider.of<AuthService>(context);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Icon(Icons.admin_panel_settings, color: Colors.white),
            const SizedBox(width: 10),
            const Text('لوحة المشرف', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        backgroundColor: Colors.amber.shade700,
        elevation: 0,
        centerTitle: true,
        actions: [
          // 🔔 زر الإشعارات مع عداد real-time
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('admin_notifications')
                .where('isRead', isEqualTo: false)
                .snapshots(),
            builder: (context, snapshot) {
              final int unreadCount =
                  snapshot.hasData ? snapshot.data!.docs.length : 0;
              return Stack(
                children: [
                  IconButton(
                    icon: const Icon(Icons.notifications, color: Colors.white),
                    tooltip: 'الإشعارات',
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const AdminNotificationsScreen(),
                        ),
                      );
                    },
                  ),
                  if (unreadCount > 0)
                    Positioned(
                      right: 6,
                      top: 6,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: const BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                        ),
                        constraints: const BoxConstraints(
                            minWidth: 18, minHeight: 18),
                        child: Text(
                          unreadCount > 99 ? '99+' : '$unreadCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white),
            tooltip: 'تسجيل الخروج',
            onPressed: () async {
              await authService.logout();
            },
          ),
        ],
      ),
      body: Container(
        color: Colors.grey.shade50,
        child: _adminTabs[_selectedTab],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, -2)),
          ],
        ),
        child: BottomNavigationBar(
          currentIndex: _selectedTab,
          onTap: (index) => setState(() => _selectedTab = index),
          type: BottomNavigationBarType.fixed,
          backgroundColor: Colors.white,
          selectedItemColor: Colors.amber.shade700,
          unselectedItemColor: Colors.grey.shade600,
          elevation: 8,
          selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600),
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.receipt_long),
              label: 'الطلبات',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.inventory),
              label: 'المنتجات',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.people),
              label: 'المستخدمين',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.bar_chart),
              label: 'الإحصائيات',
            ),
          ],
        ),
      ),
    );
  }
}

// ====================================
// شاشة إدارة المنتجات (تصميم حديث)
// ====================================
class AdminProductsScreen extends StatefulWidget {
  const AdminProductsScreen({Key? key}) : super(key: key);

  @override
  State<AdminProductsScreen> createState() => _AdminProductsScreenState();
}

class _AdminProductsScreenState extends State<AdminProductsScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _isLoading = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _toggleProductAvailability(String productId, bool currentStatus) async {
    try {
      setState(() => _isLoading = true);
      await _firestore.collection('products').doc(productId).update({
        'isAvailable': !currentStatus,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(!currentStatus ? '✅ تم تفعيل المنتج' : '⛔ تم تعطيل المنتج'),
            backgroundColor: !currentStatus ? Colors.green : Colors.orange,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (error) {
      print('❌ خطأ في تحديث حالة المنتج: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('حدث خطأ أثناء التحديث'), backgroundColor: Colors.red, behavior: SnackBarBehavior.floating),
        );
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteProduct(String productId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('حذف المنتج'),
        content: const Text('هل أنت متأكد من حذف هذا المنتج نهائياً؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30))),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      try {
        setState(() => _isLoading = true);
        await _firestore.collection('products').doc(productId).delete();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('✅ تم حذف المنتج بنجاح'), backgroundColor: Colors.green, behavior: SnackBarBehavior.floating),
          );
        }
      } catch (error) {
        print('❌ خطأ في حذف المنتج: $error');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('حدث خطأ أثناء الحذف'), backgroundColor: Colors.red, behavior: SnackBarBehavior.floating),
          );
        }
      } finally {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // شريط البحث والإضافة
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [BoxShadow(color: Colors.grey.shade200, blurRadius: 4, offset: const Offset(0, 2))],
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'بحث عن منتج...',
                    prefixIcon: const Icon(Icons.search, color: Colors.amber),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none),
                    filled: true,
                    fillColor: Colors.grey.shade100,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  ),
                  onChanged: (value) => setState(() => _searchQuery = value.toLowerCase()),
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton.icon(
                onPressed: () => _showAddProductDialog(context),
                icon: const Icon(Icons.add),
                label: const Text('إضافة منتج'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.amber.shade700,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                ),
              ),
            ],
          ),
        ),

        // قائمة المنتجات
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: _firestore.collection('products').orderBy('createdAt', descending: true).snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(child: Text('❌ حدث خطأ في تحميل المنتجات', style: TextStyle(color: Colors.grey.shade600)));
              }
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator(color: Colors.amber));
              }
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.inventory, size: 80, color: Colors.grey.shade300),
                      const SizedBox(height: 16),
                      Text('لا توجد منتجات', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500, color: Colors.grey.shade600)),
                      const SizedBox(height: 8),
                      Text('أضف منتجات جديدة لإدارتها', style: TextStyle(color: Colors.grey.shade500)),
                    ],
                  ),
                );
              }

              final products = snapshot.data!.docs;
              final filteredProducts = products.where((product) {
                final data = product.data() as Map<String, dynamic>;
                final name = (data['name'] as String? ?? '').toLowerCase();
                final category = (data['category'] as String? ?? '').toLowerCase();
                return name.contains(_searchQuery) || category.contains(_searchQuery);
              }).toList();

              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: filteredProducts.length,
                itemBuilder: (context, index) {
                  final product = filteredProducts[index];
                  final data = product.data() as Map<String, dynamic>;
                  final String name = data['name'] ?? 'بدون اسم';
                  final String category = data['category'] ?? 'غير مصنف';
                  final num price = data['price'] ?? 0;
                  final bool isAvailable = data['isAvailable'] == true;
                  final String? imageUrl = data['imageUrl'];

                  return Card(
                    elevation: 0,
                    margin: const EdgeInsets.only(bottom: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: Colors.grey.shade200)),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          // صورة المنتج
                          ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              width: 70,
                              height: 70,
                              color: Colors.grey.shade100,
                              child: imageUrl != null && imageUrl.isNotEmpty
                                  ? Image.network(imageUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Icon(Icons.image, color: Colors.grey.shade400))
                                  : Icon(Icons.image, color: Colors.grey.shade400),
                            ),
                          ),
                          const SizedBox(width: 16),
                          // معلومات المنتج
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                const SizedBox(height: 4),
                                Text(category, style: TextStyle(fontSize: 13, color: Colors.grey.shade600)),
                                const SizedBox(height: 4),
                                Text('${price.toStringAsFixed(2)} ج.م', style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.amber)),
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: (isAvailable ? Colors.green : Colors.red).withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    isAvailable ? 'متاح' : 'غير متاح',
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: isAvailable ? Colors.green : Colors.red),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // أزرار الإجراءات
                          Column(
                            children: [
                              IconButton(
                                icon: const Icon(Icons.edit, color: Colors.blue),
                                onPressed: () => _showEditProductDialog(context, product.id, data),
                                style: IconButton.styleFrom(backgroundColor: Colors.blue.shade50),
                              ),
                              const SizedBox(height: 4),
                              IconButton(
                                icon: Icon(isAvailable ? Icons.toggle_on : Icons.toggle_off, color: isAvailable ? Colors.green : Colors.grey, size: 30),
                                onPressed: _isLoading ? null : () => _toggleProductAvailability(product.id, isAvailable),
                              ),
                              const SizedBox(height: 4),
                              IconButton(
                                icon: const Icon(Icons.delete, color: Colors.red),
                                onPressed: _isLoading ? null : () => _deleteProduct(product.id),
                                style: IconButton.styleFrom(backgroundColor: Colors.red.shade50),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  void _showAddProductDialog(BuildContext context) {
    final TextEditingController nameController = TextEditingController();
    final TextEditingController priceController = TextEditingController();
    final TextEditingController categoryController = TextEditingController();
    final TextEditingController imageUrlController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: const Text('إضافة منتج جديد', style: TextStyle(fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameController, decoration: _inputDecoration('اسم المنتج'), textAlign: TextAlign.right),
              const SizedBox(height: 12),
              TextField(controller: priceController, decoration: _inputDecoration('السعر (ج.م)'), keyboardType: TextInputType.number, textAlign: TextAlign.right),
              const SizedBox(height: 12),
              TextField(controller: categoryController, decoration: _inputDecoration('التصنيف'), textAlign: TextAlign.right),
              const SizedBox(height: 12),
              TextField(controller: imageUrlController, decoration: _inputDecoration('رابط الصورة (اختياري)'), textAlign: TextAlign.right),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء', style: TextStyle(color: Colors.grey))),
          ElevatedButton(
            onPressed: () async {
              final name = nameController.text.trim();
              final priceText = priceController.text.trim();
              final category = categoryController.text.trim();
              if (name.isEmpty || priceText.isEmpty || category.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('الرجاء ملء جميع الحقول المطلوبة'), backgroundColor: Colors.red, behavior: SnackBarBehavior.floating));
                return;
              }
              final price = double.tryParse(priceText) ?? 0;
              try {
                setState(() => _isLoading = true);
                await _firestore.collection('products').add({
                  'name': name,
                  'price': price,
                  'category': category,
                  'imageUrl': imageUrlController.text.trim(),
                  'isAvailable': true,
                  'createdAt': FieldValue.serverTimestamp(),
                  'updatedAt': FieldValue.serverTimestamp(),
                });
                if (mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('✅ تم إضافة المنتج بنجاح'), backgroundColor: Colors.green, behavior: SnackBarBehavior.floating));
                }
              } catch (error) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('❌ حدث خطأ أثناء إضافة المنتج'), backgroundColor: Colors.red, behavior: SnackBarBehavior.floating));
                }
              } finally {
                setState(() => _isLoading = false);
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.amber.shade700, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30))),
            child: const Text('إضافة'),
          ),
        ],
      ),
    );
  }

  void _showEditProductDialog(BuildContext context, String productId, Map<String, dynamic> data) {
    final TextEditingController nameController = TextEditingController(text: data['name'] ?? '');
    final TextEditingController priceController = TextEditingController(text: (data['price'] ?? 0).toString());
    final TextEditingController categoryController = TextEditingController(text: data['category'] ?? '');
    final TextEditingController imageUrlController = TextEditingController(text: data['imageUrl'] ?? '');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: const Text('تعديل المنتج', style: TextStyle(fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameController, decoration: _inputDecoration('اسم المنتج'), textAlign: TextAlign.right),
              const SizedBox(height: 12),
              TextField(controller: priceController, decoration: _inputDecoration('السعر (ج.م)'), keyboardType: TextInputType.number, textAlign: TextAlign.right),
              const SizedBox(height: 12),
              TextField(controller: categoryController, decoration: _inputDecoration('التصنيف'), textAlign: TextAlign.right),
              const SizedBox(height: 12),
              TextField(controller: imageUrlController, decoration: _inputDecoration('رابط الصورة'), textAlign: TextAlign.right),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء', style: TextStyle(color: Colors.grey))),
          ElevatedButton(
            onPressed: () async {
              final name = nameController.text.trim();
              final priceText = priceController.text.trim();
              final category = categoryController.text.trim();
              if (name.isEmpty || priceText.isEmpty || category.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('الرجاء ملء جميع الحقول المطلوبة'), backgroundColor: Colors.red, behavior: SnackBarBehavior.floating));
                return;
              }
              final price = double.tryParse(priceText) ?? 0;
              try {
                setState(() => _isLoading = true);
                await _firestore.collection('products').doc(productId).update({
                  'name': name,
                  'price': price,
                  'category': category,
                  'imageUrl': imageUrlController.text.trim(),
                  'updatedAt': FieldValue.serverTimestamp(),
                });
                if (mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('✅ تم تحديث المنتج بنجاح'), backgroundColor: Colors.green, behavior: SnackBarBehavior.floating));
                }
              } catch (error) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('❌ حدث خطأ أثناء تحديث المنتج'), backgroundColor: Colors.red, behavior: SnackBarBehavior.floating));
                }
              } finally {
                setState(() => _isLoading = false);
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.amber.shade700, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30))),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: Colors.amber.shade700)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    );
  }
}

// ====================================
// شاشة إدارة المستخدمين (تصميم حديث)
// ====================================
class AdminUsersScreen extends StatelessWidget {
  const AdminUsersScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('users').orderBy('createdAt', descending: true).snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('❌ حدث خطأ في تحميل المستخدمين', style: TextStyle(color: Colors.grey.shade600)));
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: Colors.amber));
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.people, size: 80, color: Colors.grey.shade300),
                const SizedBox(height: 16),
                Text('لا يوجد مستخدمين مسجلين', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500, color: Colors.grey.shade600)),
              ],
            ),
          );
        }

        final users = snapshot.data!.docs;
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: users.length,
          itemBuilder: (context, index) {
            final user = users[index];
            final data = user.data() as Map<String, dynamic>;
            final String userId = user.id;
            final String name = data['name'] ?? 'مستخدم';
            final String email = data['email'] ?? 'بدون بريد';
            final String phone = data['phone'] ?? 'بدون رقم';
            final bool isAdmin = data['isAdmin'] == true;
            final Timestamp? createdAt = data['createdAt'];

            return Card(
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: Colors.grey.shade200)),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: isAdmin ? Colors.amber.shade100 : Colors.blue.shade50,
                      child: Icon(isAdmin ? Icons.admin_panel_settings : Icons.person, color: isAdmin ? Colors.amber.shade800 : Colors.blue.shade700),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          const SizedBox(height: 4),
                          Text(email, style: TextStyle(fontSize: 13, color: Colors.grey.shade600)),
                          const SizedBox(height: 2),
                          Text(phone, style: TextStyle(fontSize: 12, color: Colors.green.shade700)),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: isAdmin ? Colors.amber.shade50 : Colors.grey.shade100,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  isAdmin ? 'مشرف' : 'مستخدم',
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: isAdmin ? Colors.amber.shade800 : Colors.grey.shade700),
                                ),
                              ),
                              const SizedBox(width: 8),
                              if (createdAt != null)
                                Text(DateFormat('yyyy-MM-dd').format(createdAt.toDate()), style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.edit, color: Colors.amber),
                      onPressed: () => _showEditUserDialog(context, userId, data),
                      style: IconButton.styleFrom(backgroundColor: Colors.amber.shade50),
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

  void _showEditUserDialog(BuildContext context, String userId, Map<String, dynamic> data) {
    final TextEditingController nameController = TextEditingController(text: data['name'] ?? '');
    final TextEditingController phoneController = TextEditingController(text: data['phone'] ?? '');
    bool isAdmin = data['isAdmin'] == true;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
          title: const Text('تعديل بيانات المستخدم', style: TextStyle(fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameController, decoration: _inputDecoration('الاسم'), textAlign: TextAlign.right),
              const SizedBox(height: 12),
              TextField(controller: phoneController, decoration: _inputDecoration('رقم الهاتف'), keyboardType: TextInputType.phone, textAlign: TextAlign.right),
              const SizedBox(height: 12),
              Row(
                children: [
                  Checkbox(value: isAdmin, onChanged: (val) => setState(() => isAdmin = val ?? false), activeColor: Colors.amber),
                  const Text('صلاحية المشرف', style: TextStyle(fontSize: 14)),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء', style: TextStyle(color: Colors.grey))),
            ElevatedButton(
              onPressed: () async {
                final name = nameController.text.trim();
                final phone = phoneController.text.trim();
                try {
                  await FirebaseFirestore.instance.collection('users').doc(userId).update({
                    'name': name,
                    'phone': phone,
                    'isAdmin': isAdmin,
                    if (isAdmin && !(data['isAdmin'] == true)) 'adminSince': FieldValue.serverTimestamp(),
                  });
                  if (context.mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('✅ تم تحديث بيانات المستخدم'), backgroundColor: Colors.green, behavior: SnackBarBehavior.floating));
                  }
                } catch (error) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('❌ حدث خطأ أثناء التحديث'), backgroundColor: Colors.red, behavior: SnackBarBehavior.floating));
                  }
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.amber.shade700, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30))),
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: Colors.amber.shade700)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    );
  }
}

// ====================================
// شاشة الإحصائيات (تصميم حديث)
// ====================================
class AdminStatisticsScreen extends StatelessWidget {
  const AdminStatisticsScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final authService = Provider.of<AuthService>(context);
    return FutureBuilder<Map<String, dynamic>>(
      future: Future.wait([_loadStatistics(), authService.getOrderStatistics(), authService.getUserStatistics()])
          .then((results) => {...results[0], ...results[1], ...results[2]}),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: Colors.amber));
        }
        if (snapshot.hasError) {
          return Center(child: Text('❌ حدث خطأ في تحميل الإحصائيات', style: TextStyle(color: Colors.grey.shade600)));
        }
        final stats = snapshot.data ?? {};
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildModernCard(
              title: 'الإحصائيات العامة',
              color: Colors.amber,
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildStatTile(icon: Icons.shopping_cart, color: Colors.green, title: 'إجمالي الطلبات', value: '${stats['totalOrders'] ?? 0}'),
                      _buildStatTile(icon: Icons.person, color: Colors.blue, title: 'إجمالي المستخدمين', value: '${stats['totalUsers'] ?? 0}'),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildStatTile(icon: Icons.inventory, color: Colors.purple, title: 'إجمالي المنتجات', value: '${stats['totalProducts'] ?? 0}'),
                      _buildStatTile(icon: Icons.attach_money, color: Colors.orange, title: 'إجمالي المبيعات', value: '${stats['totalRevenue'] ?? 0} ج.م'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _buildModernCard(
              title: 'حالة الطلبات',
              color: Colors.blue,
              child: Column(
                children: [
                  _buildStatusRow('جديد', stats['newOrders'] ?? 0, Colors.blue),
                  _buildStatusRow('قيد التجهيز', stats['processingOrders'] ?? 0, Colors.orange),
                  _buildStatusRow('في الطريق', stats['shippingOrders'] ?? 0, Colors.purple),
                  _buildStatusRow('مكتمل', stats['completedOrders'] ?? 0, Colors.green),
                  _buildStatusRow('ملغي', stats['cancelledOrders'] ?? 0, Colors.red),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _buildModernCard(
              title: 'إحصائيات المستخدمين',
              color: Colors.teal,
              child: Column(
                children: [
                  _buildUserStatRow('المستخدمين النشطين', stats['activeUsers'] ?? 0, Icons.person, Colors.green),
                  _buildUserStatRow('المستخدمين غير النشطين', stats['inactiveUsers'] ?? 0, Icons.person_outline, Colors.orange),
                  _buildUserStatRow('المشرفين', stats['adminUsers'] ?? 0, Icons.admin_panel_settings, Colors.blue),
                  _buildUserStatRow('متوسط الطلبات للمستخدم', double.parse(stats['averageOrdersPerUser'] ?? '0'), Icons.shopping_cart, Colors.purple),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _buildModernCard(
              title: 'نسبة الإلغاء',
              color: Colors.red,
              child: Column(
                children: [
                  LinearProgressIndicator(
                    value: (stats['cancelledOrders'] ?? 0) / (stats['totalOrders'] ?? 1),
                    backgroundColor: Colors.grey.shade200,
                    valueColor: const AlwaysStoppedAnimation<Color>(Colors.red),
                    minHeight: 12,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('نسبة الإلغاء: ${stats['cancellationRate'] ?? '0.00'}%', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red)),
                      Text('${stats['cancelledOrders'] ?? 0} طلب ملغي', style: TextStyle(color: Colors.grey.shade600)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _buildModernCard(
              title: 'آخر الطلبات',
              color: Colors.purple,
              child: StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance.collection('orders').orderBy('createdAt', descending: true).limit(5).snapshots(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                  final orders = snapshot.data!.docs;
                  if (orders.isEmpty) return const Text('لا توجد طلبات', style: TextStyle(color: Colors.grey));
                  return Column(
                    children: orders.map((order) {
                      final data = order.data() as Map<String, dynamic>;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            CircleAvatar(backgroundColor: _getStatusColor(data['status']), radius: 18, child: const Icon(Icons.receipt, size: 16, color: Colors.white)),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(data['userName'] ?? 'مستخدم', style: const TextStyle(fontWeight: FontWeight.w500)),
                                  Text('${data['total'] ?? 0} ج.م • ${DateFormat('dd/MM').format((data['createdAt'] as Timestamp).toDate())}', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(color: _getStatusColor(data['status']).withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
                              child: Text(data['status'] ?? 'غير محدد', style: TextStyle(fontSize: 12, color: _getStatusColor(data['status']))),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildModernCard({required String title, required Color color, required Widget child}) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: BorderSide(color: color.withOpacity(0.3))),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(width: 6, height: 24, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
                const SizedBox(width: 12),
                Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 16),
            child,
          ],
        ),
      ),
    );
  }

  Widget _buildStatTile({required IconData icon, required Color color, required String title, required String value}) {
    return Column(
      children: [
        CircleAvatar(backgroundColor: color.withOpacity(0.1), radius: 28, child: Icon(icon, color: color, size: 28)),
        const SizedBox(height: 8),
        Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color)),
        Text(title, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
      ],
    );
  }

  Widget _buildStatusRow(String status, int count, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 12),
          Expanded(child: Text(status, style: const TextStyle(fontSize: 14))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
            child: Text('$count', style: TextStyle(fontWeight: FontWeight.bold, color: color)),
          ),
        ],
      ),
    );
  }

  Widget _buildUserStatRow(String title, dynamic value, IconData icon, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 12),
          Expanded(child: Text(title, style: const TextStyle(fontSize: 14))),
          Text(
            value is double ? value.toStringAsFixed(2) : value.toString(),
            style: TextStyle(fontWeight: FontWeight.bold, color: color),
          ),
        ],
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'جديد': return Colors.blue;
      case 'قيد التجهيز': return Colors.orange;
      case 'في الطريق': return Colors.purple;
      case 'تم التسليم': case 'مكتمل': return Colors.green;
      case 'ملغي': return Colors.red;
      default: return Colors.grey;
    }
  }

  Future<Map<String, dynamic>> _loadStatistics() async {
    try {
      final productsQuery = await FirebaseFirestore.instance.collection('products').get();
      return {'totalProducts': productsQuery.docs.length};
    } catch (error) {
      print('❌ خطأ في تحميل الإحصائيات: $error');
      return {'totalProducts': 0};
    }
  }
}