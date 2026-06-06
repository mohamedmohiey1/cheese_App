import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import '../services/auth_service.dart';

class AddressesScreen extends StatefulWidget {
  const AddressesScreen({super.key});

  @override
  State<AddressesScreen> createState() => _AddressesScreenState();
}

class _AddressesScreenState extends State<AddressesScreen> {
  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthService>(context);
    final user = auth.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text('العناوين', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.amber,
        elevation: 2,
        actions: [
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth > 800) {
                return IconButton(
                  icon: const Icon(Icons.add_location_alt),
                  onPressed: user != null ? () => _addAddress(context, user.uid) : null,
                  tooltip: 'إضافة عنوان',
                );
              }
              return const SizedBox.shrink();
            },
          ),
        ],
      ),
      body: user == null
          ? _buildNotLoggedIn()
          : LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth > 800) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildSidebar(user, auth),
                      Expanded(
                        child: _buildAddressesContent(user.uid),
                      ),
                    ],
                  );
                } else {
                  return _buildAddressesContent(user.uid);
                }
              },
            ),
      floatingActionButton: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth <= 800) {
            return FloatingActionButton(
              backgroundColor: Colors.amber,
              child: const Icon(Icons.add),
              onPressed: user != null ? () => _addAddress(context, user.uid) : null,
            );
          }
          return const SizedBox.shrink();
        },
      ),
    );
  }

  // ======================= القائمة الجانبية للويب =======================
  Widget _buildSidebar(User user, AuthService auth) {
    return Container(
      width: 250,
      color: Colors.grey[100],
      child: Column(
        children: [
          const SizedBox(height: 30),
          CircleAvatar(
            radius: 40,
            backgroundColor: Colors.amber[100],
            child: Icon(Icons.person, size: 40, color: Colors.amber[700]),
          ),
          const SizedBox(height: 10),
          Text(
            user.email?.split('@')[0] ?? 'مستخدم',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 30),
          ListTile(
            leading: const Icon(Icons.home),
            title: const Text('الرئيسية'),
            onTap: () => Navigator.pop(context),
          ),
          ListTile(
            leading: const Icon(Icons.info),
            title: const Text('معلومات الحساب'),
            onTap: () {
              Navigator.pushNamed(context, '/account');
            },
          ),
          const Spacer(),
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: const Text('تسجيل الخروج'),
            onTap: () => _logout(context, auth),
          ),
        ],
      ),
    );
  }

  // ======================= محتوى العناوين الرئيسي =======================
  Widget _buildAddressesContent(String userId) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('addresses')
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return _buildNoAddresses(userId);
        }

        final addresses = snapshot.data!.docs;

        return LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth > 800) {
              return GridView.builder(
                padding: const EdgeInsets.all(16),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  childAspectRatio: 1.6,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                ),
                itemCount: addresses.length,
                itemBuilder: (context, index) {
                  final address = addresses[index];
                  final data = address.data() as Map<String, dynamic>;
                  return _buildAddressCard(userId, address.id, data);
                },
              );
            } else {
              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: addresses.length,
                itemBuilder: (context, index) {
                  final address = addresses[index];
                  final data = address.data() as Map<String, dynamic>;
                  return _buildAddressCard(userId, address.id, data);
                },
              );
            }
          },
        );
      },
    );
  }

  // بطاقة العنوان (مشتركة)
  Widget _buildAddressCard(String userId, String addressId, Map<String, dynamic> data) {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: const Icon(Icons.location_on, color: Colors.amber),
        title: Text(
          data['title'] ?? 'عنوان',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(data['address'] ?? ''),
            const SizedBox(height: 4),
            Text(
              _formatAddressDetails(data),
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.edit, color: Colors.blue),
              onPressed: () => _editAddress(context, userId, addressId, data),
            ),
            IconButton(
              icon: const Icon(Icons.delete, color: Colors.red),
              onPressed: () => _deleteAddress(context, userId, addressId),
            ),
          ],
        ),
        onTap: () => _showAddressDetails(context, data),
      ),
    );
  }

  // تنسيق تفاصيل العنوان للعرض
  String _formatAddressDetails(Map<String, dynamic> data) {
    List<String> parts = [];
    if (data['city']?.toString().isNotEmpty == true) {
      parts.add(data['city']!);
    }
    if (data['area']?.toString().isNotEmpty == true) {
      parts.add(data['area']!);
    }
    if (data['building']?.toString().isNotEmpty == true) {
      parts.add('مبنى ${data['building']}');
    }
    return parts.join(' - ');
  }

  Widget _buildNotLoggedIn() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.person_off, size: 80, color: Colors.grey),
          SizedBox(height: 16),
          Text('يجب تسجيل الدخول لعرض العناوين'),
        ],
      ),
    );
  }

  Widget _buildNoAddresses(String userId) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.location_on_outlined, size: 80, color: Colors.grey),
          const SizedBox(height: 16),
          const Text(
            'لا توجد عناوين محفوظة',
            style: TextStyle(fontSize: 18, color: Colors.grey),
          ),
          const SizedBox(height: 8),
          const Text(
            'يمكنك إضافة عناوين لتسهيل عملية الشراء',
            style: TextStyle(color: Colors.grey),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () => _addAddress(context, userId),
            icon: const Icon(Icons.add_location_alt),
            label: const Text('إضافة عنوان جديد'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.amber,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
          ),
        ],
      ),
    );
  }

  void _showAddressDetails(BuildContext context, Map<String, dynamic> address) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(address['title'] ?? 'تفاصيل العنوان'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDetailRow('المدينة:', address['city'] ?? 'غير محدد'),
              _buildDetailRow('المنطقة:', address['area'] ?? 'غير محدد'),
              _buildDetailRow('العنوان:', address['address'] ?? 'غير محدد'),
              if (address['building']?.isNotEmpty == true)
                _buildDetailRow('المبنى:', address['building']),
              if (address['floor']?.isNotEmpty == true)
                _buildDetailRow('الطابق:', address['floor']),
              if (address['apartment']?.isNotEmpty == true)
                _buildDetailRow('الشقة:', address['apartment']),
              if (address['placeName']?.isNotEmpty == true)
                _buildDetailRow('اسم المكان:', address['placeName']),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(value),
          ),
        ],
      ),
    );
  }

  // ======================= عمليات CRUD =======================

  /// إضافة عنوان جديد
  Future<void> _addAddress(BuildContext context, String userId) async {
    final formKey = GlobalKey<FormState>();
    final titleController = TextEditingController();
    final cityController = TextEditingController(text: 'الكوم الكبير');
    final areaController = TextEditingController();
    final addressController = TextEditingController();
    final buildingController = TextEditingController();
    final floorController = TextEditingController();
    final apartmentController = TextEditingController();
    final placeNameController = TextEditingController();

    return showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إضافة عنوان جديد'),
        content: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildField(titleController, 'اسم العنوان (مثل: المنزل)', Icons.title, required: true),
                const SizedBox(height: 10),
                _buildField(cityController, 'المدينة', Icons.location_city, required: true),
                const SizedBox(height: 10),
                _buildField(areaController, 'المنطقة', Icons.map, required: true),
                const SizedBox(height: 10),
                _buildField(addressController, 'العنوان التفصيلي', Icons.location_on, required: true, maxLines: 2),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: _buildField(buildingController, 'المبنى', Icons.home)),
                    const SizedBox(width: 8),
                    Expanded(child: _buildField(floorController, 'الطابق', Icons.stairs)),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: _buildField(apartmentController, 'الشقة', Icons.door_front_door)),
                    const SizedBox(width: 8),
                    Expanded(child: _buildField(placeNameController, 'اسم المكان', Icons.place)),
                  ],
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (formKey.currentState!.validate()) {
                Navigator.pop(dialogContext);
                await _saveAddress(userId, {
                  'title': titleController.text.trim(),
                  'city': cityController.text.trim(),
                  'area': areaController.text.trim(),
                  'address': addressController.text.trim(),
                  'building': buildingController.text.trim(),
                  'floor': floorController.text.trim(),
                  'apartment': apartmentController.text.trim(),
                  'placeName': placeNameController.text.trim(),
                  'createdAt': FieldValue.serverTimestamp(),
                });
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.amber),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  /// تعديل عنوان
  Future<void> _editAddress(BuildContext context, String userId, String addressId, Map<String, dynamic> currentData) async {
    final formKey = GlobalKey<FormState>();
    final titleController = TextEditingController(text: currentData['title'] ?? '');
    final cityController = TextEditingController(text: currentData['city'] ?? 'الكوم الكبير');
    final areaController = TextEditingController(text: currentData['area'] ?? '');
    final addressController = TextEditingController(text: currentData['address'] ?? '');
    final buildingController = TextEditingController(text: currentData['building'] ?? '');
    final floorController = TextEditingController(text: currentData['floor'] ?? '');
    final apartmentController = TextEditingController(text: currentData['apartment'] ?? '');
    final placeNameController = TextEditingController(text: currentData['placeName'] ?? '');

    return showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تعديل العنوان'),
        content: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildField(titleController, 'اسم العنوان', Icons.title, required: true),
                const SizedBox(height: 10),
                _buildField(cityController, 'المدينة', Icons.location_city, required: true),
                const SizedBox(height: 10),
                _buildField(areaController, 'المنطقة', Icons.map, required: true),
                const SizedBox(height: 10),
                _buildField(addressController, 'العنوان التفصيلي', Icons.location_on, required: true, maxLines: 2),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: _buildField(buildingController, 'المبنى', Icons.home)),
                    const SizedBox(width: 8),
                    Expanded(child: _buildField(floorController, 'الطابق', Icons.stairs)),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: _buildField(apartmentController, 'الشقة', Icons.door_front_door)),
                    const SizedBox(width: 8),
                    Expanded(child: _buildField(placeNameController, 'اسم المكان', Icons.place)),
                  ],
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (formKey.currentState!.validate()) {
                Navigator.pop(dialogContext);
                await _updateAddress(userId, addressId, {
                  'title': titleController.text.trim(),
                  'city': cityController.text.trim(),
                  'area': areaController.text.trim(),
                  'address': addressController.text.trim(),
                  'building': buildingController.text.trim(),
                  'floor': floorController.text.trim(),
                  'apartment': apartmentController.text.trim(),
                  'placeName': placeNameController.text.trim(),
                });
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.amber),
            child: const Text('تحديث'),
          ),
        ],
      ),
    );
  }

  /// حذف عنوان
  Future<void> _deleteAddress(BuildContext context, String userId, String addressId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تأكيد الحذف'),
        content: const Text('هل أنت متأكد من حذف هذا العنوان؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('حذف'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('addresses')
          .doc(addressId)
          .delete();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حذف العنوان'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      debugPrint('خطأ في الحذف: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('فشل الحذف: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  /// حفظ عنوان جديد في Firestore
  Future<void> _saveAddress(String userId, Map<String, dynamic> data) async {
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('addresses')
          .add(data);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حفظ العنوان بنجاح'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      debugPrint('خطأ في حفظ العنوان: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('فشل حفظ العنوان: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  /// تحديث عنوان موجود
  Future<void> _updateAddress(String userId, String addressId, Map<String, dynamic> data) async {
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('addresses')
          .doc(addressId)
          .update(data);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تحديث العنوان بنجاح'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      debugPrint('خطأ في تحديث العنوان: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('فشل التحديث: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  /// دالة مساعدة لبناء حقول الإدخال
  Widget _buildField(TextEditingController controller, String label, IconData icon,
      {bool required = false, int maxLines = 1}) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      validator: required
          ? (value) => value == null || value.isEmpty ? 'هذا الحقل مطلوب' : null
          : null,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: Colors.amber),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  /// تسجيل الخروج
  Future<void> _logout(BuildContext context, AuthService auth) async {
    final confirmed = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تسجيل الخروج'),
        content: const Text('هل أنت متأكد من تسجيل الخروج؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('تسجيل الخروج'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await auth.logout();
      if (context.mounted) {
        Navigator.pushReplacementNamed(context, '/login');
      }
    }
  }
}