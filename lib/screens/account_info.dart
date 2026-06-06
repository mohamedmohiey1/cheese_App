import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/auth_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'login_screen.dart';

class AccountInfoScreen extends StatefulWidget {
  @override
  _AccountInfoScreenState createState() => _AccountInfoScreenState();
}

class _AccountInfoScreenState extends State<AccountInfoScreen> {
  bool _isEditing = false;
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  bool _isSaving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthService>(context);
    final user = auth.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: Text('معلومات الحساب'),
        actions: [
          if (auth.isAdmin)
            Container(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              margin: EdgeInsets.only(right: 8),
              decoration: BoxDecoration(
                color: Colors.amber[700],
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Icon(Icons.verified, size: 14, color: Colors.white),
                  SizedBox(width: 4),
                  Text(
                    'أدمن',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      body: user == null
          ? _buildNotLoggedIn()
          : StreamBuilder<DocumentSnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(user.uid)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.error_outline, size: 60, color: Colors.red),
                        SizedBox(height: 10),
                        Text(
                          'حدث خطأ في تحميل البيانات',
                          style: TextStyle(color: Colors.red),
                        ),
                        SizedBox(height: 20),
                        ElevatedButton(
                          onPressed: () => setState(() {}),
                          child: Text('إعادة المحاولة'),
                        ),
                      ],
                    ),
                  );
                }

                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 16),
                        Text('جاري تحميل البيانات...'),
                      ],
                    ),
                  );
                }

                final userData = snapshot.data?.data() as Map<String, dynamic>?;

                return _buildUserInfo(context, auth, user, userData);
              },
            ),
    );
  }

  Widget _buildNotLoggedIn() {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.person_off,
              size: 80,
              color: Colors.grey[400],
            ),
            SizedBox(height: 20),
            Text(
              'لم تقم بتسجيل الدخول',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.grey[600],
              ),
            ),
            SizedBox(height: 10),
            Text(
              'يجب تسجيل الدخول لعرض معلومات الحساب',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey[500],
              ),
            ),
            SizedBox(height: 30),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => LoginScreen()),
                );
              },
              icon: Icon(Icons.login),
              label: Text('تسجيل الدخول'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.amber[700],
                foregroundColor: Colors.white,
                padding: EdgeInsets.symmetric(horizontal: 30, vertical: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
Widget _buildUserInfo(BuildContext context, AuthService auth, User user,
    Map<String, dynamic>? userData) {
  final name = userData?['name']?.toString() ?? user.email?.split('@')[0] ?? 'مستخدم';
  final phone = userData?['phone']?.toString() ?? 'غير محدد';
  final email = user.email ?? 'غير محدد';
  final createdAt = userData?['createdAt'] as Timestamp?;
  final lastLogin = userData?['lastLogin'] as Timestamp?;
  final isAdmin = userData?['isAdmin'] == true;
  final role = userData?['role'] ?? 'user'; // استخراج الدور

  String formatDate(Timestamp? timestamp) {
    if (timestamp == null) return 'غير معروف';
    final date = timestamp.toDate();
    return '${date.day}/${date.month}/${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
  }

  // تحديد نص نوع الحساب ولونه
  String accountType = 'مستخدم';
  Color accountTypeColor = Colors.blue;
  if (isAdmin) {
    accountType = 'أدمن';
    accountTypeColor = const Color.fromARGB(255, 70, 64, 52);
  } else if (role == 'trader') {
    accountType = 'تاجر';
    accountTypeColor = Colors.green;
  }

  // ✅ المحتوى الرئيسي المشترك بين الموبايل والويب
  Widget buildMainContent() {
    return Column(
      children: [
        // صورة البروفايل مع رمز الأدمن
        Stack(
          children: [
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.amber[100],
              ),
              child: Icon(
                Icons.person,
                size: 60,
                color: Colors.amber[700],
              ),
            ),
            if (isAdmin)
              Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: Colors.amber[700],
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: Icon(
                    Icons.verified,
                    size: 18,
                    color: Colors.white,
                  ),
                ),
              ),
          ],
        ),
        SizedBox(height: 20),

        // معلومات الحساب
        Card(
          elevation: 3,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              children: [
                // حالة التعديل
                if (_isEditing)
                  Column(
                    children: [
                      TextField(
                        controller: _nameController..text = name,
                        decoration: InputDecoration(
                          labelText: 'الاسم',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.person),
                        ),
                      ),
                      SizedBox(height: 12),
                      TextField(
                        controller: _phoneController..text = phone,
                        decoration: InputDecoration(
                          labelText: 'رقم الهاتف',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.phone),
                        ),
                        keyboardType: TextInputType.phone,
                      ),
                      SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () {
                                setState(() => _isEditing = false);
                              },
                              child: Text('إلغاء'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.grey,
                              ),
                            ),
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: _isSaving ? null : _saveChanges,
                              child: _isSaving
                                  ? SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Text('حفظ'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.amber[700],
                                foregroundColor: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 10),
                    ],
                  ),

                // عرض المعلومات
                if (!_isEditing)
                  Column(
                    children: [
                      _infoRow(
                        icon: Icons.person,
                        label: 'الاسم',
                        value: name,
                      ),
                      Divider(height: 20),
                      _infoRow(
                        icon: Icons.email,
                        label: 'البريد الإلكتروني',
                        value: email,
                      ),
                      Divider(height: 20),
                      _infoRow(
                        icon: Icons.phone,
                        label: 'رقم الهاتف',
                        value: phone,
                      ),
                      Divider(height: 20),
                      _infoRow(
                        icon: Icons.fingerprint,
                        label: 'رقم العضوية',
                        value: user.uid.substring(0, 8).toUpperCase(),
                      ),
                      Divider(height: 20),
                      _infoRow(
                        icon: Icons.calendar_today,
                        label: 'تاريخ التسجيل',
                        value: formatDate(createdAt),
                      ),
                      Divider(height: 20),
                      _infoRow(
                        icon: Icons.access_time,
                        label: 'آخر دخول',
                        value: formatDate(lastLogin),
                      ),
                      Divider(height: 20),
                      _infoRow(
                        icon: Icons.shield,
                        label: 'نوع الحساب',
                        value: accountType,
                        valueColor: accountTypeColor,
                      ),

                      // حقول إضافية للتاجر
                      if (role == 'trader') ...[
                        Divider(height: 20),
                        _infoRow(
                          icon: Icons.store,
                          label: 'اسم المحل',
                          value: userData?['storeName']?.toString() ?? 'غير محدد',
                        ),
                        Divider(height: 20),
                        _infoRow(
                          icon: Icons.location_city,
                          label: 'المحافظة',
                          value: userData?['governorate']?.toString() ?? 'غير محدد',
                        ),
                        Divider(height: 20),
                        _infoRow(
                          icon: Icons.category,
                          label: 'نشاط التاجر',
                          value: userData?['activity']?.toString() ?? 'غير محدد',
                        ),
                        Divider(height: 20),
                        _infoRow(
                          icon: Icons.shopping_bag,
                          label: 'إجمالي الكيلوات المشتراة',
                          value: (userData?['purchasedKilos'] ?? 0).toString(),
                        ),
                      ],
                    ],
                  ),
              ],
            ),
          ),
        ),
        SizedBox(height: 20),

        // إجراءات الحساب
        Card(
          elevation: 3,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              // تعديل المعلومات
              ListTile(
                leading: Icon(
                  Icons.edit,
                  color: Colors.blue,
                ),
                title: Text('تعديل المعلومات الشخصية'),
                trailing: Icon(Icons.arrow_forward_ios, size: 16),
                onTap: () {
                  _nameController.text = name;
                  _phoneController.text = phone;
                  setState(() => _isEditing = true);
                },
              ),
              Divider(height: 0, thickness: 0.5),

              // تغيير كلمة المرور
              ListTile(
                leading: Icon(
                  Icons.lock,
                  color: Colors.orange,
                ),
                title: Text('تغيير كلمة المرور'),
                trailing: Icon(Icons.arrow_forward_ios, size: 16),
                onTap: () {
                  _showChangePasswordDialog(context, user.email);
                },
              ),
              Divider(height: 0, thickness: 0.5),

              // حذف الحساب
              ListTile(
                leading: Icon(
                  Icons.delete,
                  color: Colors.red,
                ),
                title: Text('حذف الحساب'),
                trailing: Icon(Icons.arrow_forward_ios, size: 16),
                onTap: () {
                  _showDeleteAccountDialog(context, auth, name);
                },
              ),
              Divider(height: 0, thickness: 0.5),

              // تسجيل الخروج
              ListTile(
                leading: Icon(
                  Icons.logout,
                  color: Colors.red,
                ),
                title: Text('تسجيل الخروج'),
                trailing: Icon(Icons.arrow_forward_ios, size: 16),
                onTap: () => _logout(context, auth, name),
              ),
            ],
          ),
        ),

        // معلومات إضافية
        SizedBox(height: 20),
        Container(
          padding: EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.grey[50],
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color.fromARGB(255, 210, 141, 141)),
          ),
          child: Row(
            children: [
              Icon(Icons.info, size: 18, color: Colors.grey[600]),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'جميع بياناتك محمية ولا تتم مشاركتها مع أي طرف ثالث',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ✅ القائمة الجانبية للويب
  Widget buildSidebar() {
    return Container(
      width: 250, // عرض ثابت للشريط الجانبي
      color: Colors.grey[100],
      child: Column(
        children: [
          SizedBox(height: 30),
          CircleAvatar(
            radius: 40,
            backgroundColor: Colors.amber[100],
            child: Icon(Icons.person, size: 40, color: Colors.amber[700]),
          ),
          SizedBox(height: 10),
          Text(
            name,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 4),
          Text(
            accountType,
            style: TextStyle(
              fontSize: 14,
              color: accountTypeColor,
              fontWeight: FontWeight.w500,
            ),
          ),
          SizedBox(height: 30),
          // روابط سريعة (يمكن إضافة أي خيارات تنقل)
          ListTile(
            leading: Icon(Icons.home),
            title: Text('الرئيسية'),
            onTap: () => Navigator.pop(context), // مثال
          ),
          ListTile(
            leading: Icon(Icons.settings),
            title: Text('الإعدادات'),
            onTap: () {},
          ),
          Spacer(),
          ListTile(
            leading: Icon(Icons.logout, color: Colors.red),
            title: Text('تسجيل الخروج'),
            onTap: () => _logout(context, auth, name),
          ),
        ],
      ),
    );
  }

  // ✅ الـ LayoutBuilder هو المسؤول عن الاختيار حسب حجم الشاشة
  return LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth > 800) {
        // ويب أو تابلت أفقي
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            buildSidebar(), // الشريط الجانبي الثابت
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: buildMainContent(),
              ),
            ),
          ],
        );
      } else {
        // موبايل أو تابلت عمودي
        return SingleChildScrollView(
          padding: EdgeInsets.all(16),
          child: buildMainContent(),
        );
      }
    },
  );
}

  Widget _infoRow({
    required IconData icon,
    required String label,
    required String value,
    Color valueColor = Colors.black,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: Colors.grey[600]),
        SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                ),
              ),
              SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: valueColor,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _saveChanges() async {
    final auth = Provider.of<AuthService>(context, listen: false);
    final user = auth.currentUser;
    
    if (user == null) return;
    
    if (_nameController.text.isEmpty) {
      _showError('الرجاء إدخال الاسم');
      return;
    }

    if (_phoneController.text.isEmpty) {
      _showError('الرجاء إدخال رقم الهاتف');
      return;
    }

    setState(() => _isSaving = true);

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .update({
        'name': _nameController.text.trim(),
        'phone': _phoneController.text.trim(),
        'updatedAt': DateTime.now(),
      });

      setState(() {
        _isEditing = false;
        _isSaving = false;
      });

      _showSuccess('تم تحديث المعلومات بنجاح');
    } catch (error) {
      setState(() => _isSaving = false);
      _showError('خطأ في التحديث: $error');
    }
  }

  void _showChangePasswordDialog(BuildContext context, String? email) {
    showDialog(
      context: context,
      builder: (context) {
        bool _isLoading = false;
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: Text('تغيير كلمة المرور'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'سيتم إرسال رابط تغيير كلمة المرور إلى:',
                      style: TextStyle(fontSize: 14),
                    ),
                    SizedBox(height: 5),
                    Text(
                      email ?? 'بريدك الإلكتروني',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.blue,
                      ),
                    ),
                    SizedBox(height: 15),
                    Text(
                      'اضغط على الزر أدناه لإرسال رابط إعادة تعيين كلمة المرور إلى بريدك الإلكتروني',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text('إلغاء'),
                ),
                ElevatedButton(
                  onPressed: _isLoading
                      ? null
                      : () async {
                          setState(() => _isLoading = true);
                          
                          try {
                            final auth = FirebaseAuth.instance;
                            await auth.sendPasswordResetEmail(email: email!);
                            
                            Navigator.pop(context);
                            _showSuccess('تم إرسال رابط تغيير كلمة المرور إلى بريدك الإلكتروني');
                          } catch (e) {
                            _showError('حدث خطأ: $e');
                          } finally {
                            setState(() => _isLoading = false);
                          }
                        },
                  child: _isLoading
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text('إرسال الرابط'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.amber[700],
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showDeleteAccountDialog(
      BuildContext context, AuthService auth, String userName) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.warning, color: Colors.red),
            SizedBox(width: 10),
            Text('حذف الحساب'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('هل أنت متأكد من حذف حسابك؟'),
            SizedBox(height: 10),
            Text(
              'سيتم حذف جميع بياناتك بما في ذلك:',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 5),
            Text('• معلومات الحساب'),
            Text('• المنتجات المفضلة'),
            Text('• سلة التسوق'),
            Text('• أكواد الخصم'),
            Text('• الإشعارات الخاصة بك'),
            Text('• عناوين التوصيل'),
            SizedBox(height: 10),
            Text(
              '⚠️ هذا الإجراء لا يمكن التراجع عنه!',
              style: TextStyle(
                color: Colors.red,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await _deleteUserAccount(context, auth);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: Text('حذف الحساب'),
          ),
        ],
      ),
    );
  }

  Future<void> _logout(BuildContext context, AuthService auth, String userName) async {
    final confirmed = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('تسجيل الخروج'),
        content: Text('هل أنت متأكد من تسجيل الخروج؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('تسجيل الخروج'),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await auth.logout();
        _showSuccess('تم تسجيل الخروج بنجاح');
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => LoginScreen()),
          (route) => false,
        );
      } catch (error) {
        _showError('حدث خطأ أثناء تسجيل الخروج: $error');
      }
    }
  }

  // ======================= دوال الحذف المحسنة =======================

  /// تسجيل بيانات المستخدم في مجموعة deleted_users قبل الحذف
  Future<void> _saveDeletedUserRecord(User user, Map<String, dynamic>? userData) async {
    try {
      final firestore = FirebaseFirestore.instance;
      final record = {
        'userId': user.uid,
        'email': user.email ?? '',
        'name': userData?['name'] ?? user.email?.split('@')[0] ?? 'مستخدم',
        'phone': userData?['phone'] ?? '',
        'deletedAt': FieldValue.serverTimestamp(),
        'deletionMethod': 'user_self_delete',
        'createdAt': userData?['createdAt'], // تاريخ التسجيل الأصلي
      };
      await firestore.collection('deleted_users').add(record);
      debugPrint('✅ تم تسجيل الحساب المحذوف في deleted_users');
    } catch (e) {
      debugPrint('⚠️ فشل تسجيل الحساب المحذوف: $e');
    }
  }

  Future<void> _deleteUserAccount(BuildContext context, AuthService auth) async {
    final user = auth.currentUser;
    if (user == null) {
      _showError('لا يوجد مستخدم مسجل حالياً');
      return;
    }

    final uid = user.uid;
    final firestore = FirebaseFirestore.instance;

    try {
      // 1. جلب بيانات المستخدم قبل الحذف
      final userDoc = await firestore.collection('users').doc(uid).get();
      final userData = userDoc.data();

      // 2. تسجيل الحساب المحذوف (اختياري)
      await _saveDeletedUserRecord(user, userData);

      // 3. حذف بيانات Firestore
      try {
        final batch = firestore.batch();
        batch.delete(firestore.collection('users').doc(uid));
        batch.delete(firestore.collection('favorites').doc(uid));
        batch.delete(firestore.collection('carts').doc(uid));
        batch.delete(firestore.collection('discounts').doc(uid));
        batch.delete(firestore.collection('user_notifications').doc(uid));
        await batch.commit();

        await _deleteAddresses(firestore.collection('users').doc(uid));
      } catch (e) {
        _showError('فشل حذف بيانات الحساب. يرجى المحاولة لاحقاً.');
        debugPrint('⚠️ فشل حذف Firestore: $e');
        return;
      }

      // 4. حذف حساب Firebase Authentication
      try {
        await user.delete();
        debugPrint('✅ تم حذف المستخدم من Authentication');
      } on FirebaseAuthException catch (e) {
        if (e.code == 'requires-recent-login') {
          _showError('لأسباب أمنية، يرجى تسجيل الخروج ثم إعادة تسجيل الدخول ومحاولة الحذف مرة أخرى.');
        } else {
          _showError('❌ خطأ في حذف الحساب: ${e.message}');
        }
        return;
      } catch (e) {
        _showError('❌ حدث خطأ غير متوقع في حذف الحساب');
        return;
      }

      // 5. التوجيه إلى شاشة تسجيل الدخول
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ تم حذف الحساب نهائياً'),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
        ),
      );

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => LoginScreen()),
        (route) => false,
      );
    } catch (e) {
      _showError('❌ حدث خطأ غير متوقع');
      debugPrint('⚠️ خطأ عام: $e');
    }
  }

  Future<void> _deleteAddresses(DocumentReference userDocRef) async {
    try {
      final addressesSnapshot = await userDocRef.collection('addresses').get();
      for (final doc in addressesSnapshot.docs) {
        await doc.reference.delete();
      }
    } catch (e) {
      debugPrint('⚠️ خطأ أثناء حذف العناوين: $e');
    }
  }

  // ======================= دوال الإشعارات =======================

  void _showSuccess(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }
}