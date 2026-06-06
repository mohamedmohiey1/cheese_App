// lib/services/auth_service.dart
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mo/screens/login_screen.dart';
import 'package:mo/services/notification_service.dart'; // ✅ إضافة الاستيراد

// مفتاح متاح عالمياً للتنقل
GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

// كلاس مساعد لحالات الطلبات
class OrderStatusHelper {
  static Color getStatusColor(String status) {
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

  static String getStatusIcon(String status) {
    switch (status) {
      case 'جديد':
        return '🆕';
      case 'قيد التجهيز':
        return '⏳';
      case 'في الطريق':
        return '🚚';
      case 'تم التسليم':
        return '✅';
      case 'مكتمل':
        return '🎉';
      case 'ملغي':
        return '❌';
      default:
        return '📦';
    }
  }

  static bool isUserCancellable(String status) {
    return ['جديد', 'قيد التجهيز'].contains(status);
  }

  static bool isAdminCancellable(String status) {
    return !['مكتمل', 'ملغي'].contains(status);
  }

  static List<String> getAllStatuses() {
    return ['جديد', 'قيد التجهيز', 'في الطريق', 'تم التسليم', 'مكتمل', 'ملغي'];
  }
  
  // دالة لتحديث حالة الطلب بدون أخطاء
  Future<void> updateOrderStatus(String orderId, String newStatus) async {
    try {
      await FirebaseFirestore.instance
          .collection('orders')
          .doc(orderId)
          .update({
        'status': newStatus,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      
      // إرسال إشعار للمستخدم إذا تغيرت الحالة
      final orderDoc = await FirebaseFirestore.instance
          .collection('orders')
          .doc(orderId)
          .get();
      
      if (orderDoc.exists) {
        final orderData = orderDoc.data() as Map<String, dynamic>;
        final String userId = orderData['userId']?.toString() ?? '';
        
        if (userId.isNotEmpty) {
          // يمكنك إضافة إشعار للمستخدم هنا
          await FirebaseFirestore.instance
              .collection('users')
              .doc(userId)
              .collection('notifications')
              .add({
            'title': 'تحديث حالة الطلب',
            'body': 'تم تحديث حالة طلبك إلى: $newStatus',
            'orderId': orderId,
            'read': false,
            'createdAt': FieldValue.serverTimestamp(),
          });
        }
      }
    } catch (error) {
      print('❌ خطأ في تحديث حالة الطلب: $error');
      rethrow;
    }
  }

  // دالة لإلغاء الطلب من قبل المستخدم
  Future<void> cancelOrderByUser(String orderId, {String reason = ''}) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception('يجب تسجيل الدخول أولاً');
      
      final orderDoc = await FirebaseFirestore.instance
          .collection('orders')
          .doc(orderId)
          .get();
      
      if (!orderDoc.exists) {
        throw Exception('الطلب غير موجود');
      }
      
      final orderData = orderDoc.data() as Map<String, dynamic>;
      final String orderUserId = orderData['userId']?.toString() ?? '';
      
      // التحقق من أن المستخدم هو صاحب الطلب
      if (orderUserId != user.uid) {
        throw Exception('غير مصرح لك بإلغاء هذا الطلب');
      }
      
      // التحقق من أن الحالة تسمح بالإلغاء
      final String currentStatus = orderData['status']?.toString() ?? '';
      if (currentStatus == 'ملغي' || currentStatus == 'مكتمل') {
        throw Exception('لا يمكن إلغاء الطلب في هذه الحالة');
      }
      
      await FirebaseFirestore.instance
          .collection('orders')
          .doc(orderId)
          .update({
        'status': 'ملغي',
        'cancelledReason': reason.isNotEmpty ? reason : 'تم الإلغاء من قبل المستخدم',
        'cancelledAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      
    } catch (error) {
      print('❌ خطأ في إلغاء الطلب: $error');
      rethrow;
    }
  }
  
  static String getStatusMessage(String status) {
    switch (status) {
      case 'جديد':
        return 'تم استلام طلبك بنجاح';
      case 'قيد التجهيز':
        return 'جاري تجهيز طلبك';
      case 'في الطريق':
        return 'طلبك في الطريق إليك';
      case 'تم التسليم':
        return 'تم تسليم طلبك';
      case 'مكتمل':
        return 'تم إكمال الطلب';
      case 'ملغي':
        return 'تم إلغاء الطلب';
      default:
        return 'حالة الطلب: $status';
    }
  }
}

class AuthService with ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  
  User? _currentUser;
  Map<String, dynamic>? _userData;
  bool _isAdmin = false;
  bool _isLoading = false;
  bool _isUserDataLoaded = false;
  
  User? get currentUser => _currentUser;
  Map<String, dynamic>? get userData => _userData;
  bool get isAdmin => _isAdmin;
  bool get isLoading => _isLoading;
  bool get isLoggedIn => _currentUser != null;
  bool get isUserDataLoaded => _isUserDataLoaded;

  // ============ دوال الدور (role) ============

  /// الحصول على دور المستخدم الحالي من البيانات المخزنة
  String? get role => _userData?['role'];

  /// التحقق مما إذا كان المستخدم تاجراً
  bool get isTrader => role == 'trader';

  /// التحقق مما إذا كان المستخدم عادياً
  bool get isUser => role == 'user';

  /// الحصول على دور المستخدم مباشرة من Firestore (في حالة الحاجة للتأكد)
  Future<String?> fetchUserRole(String userId) async {
    try {
      final doc = await _firestore.collection('users').doc(userId).get();
      if (doc.exists) {
        final data = doc.data();
        return data?['role'] ?? 'user';
      }
    } catch (e) {
      print('⚠️ خطأ في جلب الدور: $e');
    }
    return null;
  }

  /// تحديث الدور في الذاكرة وإعادة التحميل (اختياري)
  Future<void> refreshUserData() async {
    if (_currentUser != null) {
      await _loadUserData(_currentUser!.uid);
    }
  }

  // ✅ قائمة بالمشرفين المحددين مسبقاً - تم تحديثها بالبريد المطلوب
  final List<String> _predefinedAdminEmails = [
    'ahmedkhalil20056@gmail.com',  // ✅ المستخدم المطلوب
    // ✅ إضافة للاختبار
  ];

  AuthService() {
    print('🚀 تم إنشاء AuthService');
    
    // الاستماع لتغيرات حالة المصادقة
    _auth.authStateChanges().listen((user) async {
      print('🔄 تغيير في حالة المصادقة: ${user?.email}');
      _currentUser = user;
      
      if (user != null) {
        await _loadUserData(user.uid);
      } else {
        _resetUserData();
      }
      notifyListeners();
    });

    // تحميل بيانات المستخدم الحالي إذا كان مسجل الدخول
    if (_auth.currentUser != null) {
      print('📱 يوجد مستخدم مسجل بالفعل: ${_auth.currentUser!.email}');
      _currentUser = _auth.currentUser;
      
      // تأخير التحميل قليلاً لضمان تهيئة الـ Widgets
      Future.delayed(Duration(milliseconds: 500), () {
        _loadUserData(_auth.currentUser!.uid);
      });
    }
  }

  // إعادة تعيين بيانات المستخدم
  void _resetUserData() {
    print('🔄 إعادة تعيين بيانات المستخدم');
    _userData = null;
    _isAdmin = false;
    _isUserDataLoaded = false;
    notifyListeners();
  }
  
  // داخل AuthService
  Future<void> adminDeleteUser(String userId) async {
    // التحقق من صلاحية المشرف
    if (!_isAdmin) {
      throw AuthException('غير مصرح لك بحذف المستخدمين');
    }

    // منع المشرف من حذف نفسه (اختياري، حسب رغبتك)
    if (_currentUser?.uid == userId) {
      throw AuthException('لا يمكنك حذف حسابك بنفسك من هنا');
    }

    try {
      _isLoading = true;
      notifyListeners();

      // 1. جلب بيانات المستخدم قبل الحذف (للتسجيل في deleted_users)
      final userDoc = await _firestore.collection('users').doc(userId).get();
      if (!userDoc.exists) {
        throw AuthException('المستخدم غير موجود');
      }
      final userData = userDoc.data() as Map<String, dynamic>;

      // 2. بدء batch لحذف جميع البيانات المرتبطة
      final batch = _firestore.batch();

      // حذف وثيقة المستخدم
      batch.delete(_firestore.collection('users').doc(userId));

      // حذف المفضلة
      batch.delete(_firestore.collection('favorites').doc(userId));

      // حذف السلة
      batch.delete(_firestore.collection('carts').doc(userId));

      // حذف الخصومات
      batch.delete(_firestore.collection('discounts').doc(userId));

      // حذف إشعارات المستخدم
      batch.delete(_firestore.collection('user_notifications').doc(userId));

      // حذف طلبات المستخدم (اختياري، يمكنك تركها للاحتفاظ بالإحصائيات)
      final ordersSnapshot = await _firestore
          .collection('orders')
          .where('userId', isEqualTo: userId)
          .get();
      for (var order in ordersSnapshot.docs) {
        batch.delete(order.reference);
      }

      // حذف العناوين (المجموعة الفرعية داخل users)
      final addressesSnapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('addresses')
          .get();
      for (var address in addressesSnapshot.docs) {
        batch.delete(address.reference);
      }

      // 3. تسجيل الحساب المحذوف في مجموعة deleted_users
      final deletedData = {
        ...userData,
        'userId': userId,
        'deletedAt': FieldValue.serverTimestamp(),
        'deletedBy': _currentUser?.uid,
        'deletedByEmail': _currentUser?.email,
        'deletionMethod': 'admin_deleted',
      };
      batch.set(_firestore.collection('deleted_users').doc(), deletedData);

      // تنفيذ batch
      await batch.commit();

      print('✅ تم حذف المستخدم $userId بنجاح');
    } catch (error) {
      print('❌ خطأ في حذف المستخدم: $error');
      throw AuthException('حدث خطأ أثناء حذف المستخدم: ${error.toString()}');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
  
  // تحميل بيانات المستخدم من Firestore مع التحقق من صلاحية المشرف
  Future<void> _loadUserData(String userId) async {
    try {
      print('📥 بدء تحميل بيانات المستخدم: $userId');
      
      _isLoading = true;
      _isUserDataLoaded = false;
      notifyListeners();

      DocumentSnapshot userDoc = await _firestore
          .collection('users')
          .doc(userId)
          .get();

      if (userDoc.exists) {
        print('✅ وجد مستند المستخدم في Firestore');
        final data = userDoc.data();
        
        if (data != null && data is Map<String, dynamic>) {
          _userData = data;
          
          // ============================================
          // 🔍 التحقق من صلاحية المشرف بثلاث طرق مختلفة:
          // ============================================
          
          // 1. من الحقل isAdmin في Firestore
          final bool hasAdminField = _userData?['isAdmin'] == true;
          
          // 2. من الحقل role في Firestore
          final bool hasAdminRole = _userData?['role'] == 'admin';
          
          // 3. من القائمة الثابتة للبريد الإلكتروني
          final String userEmail = (_userData?['email'] as String? ?? '').toLowerCase().trim();
          final bool isPredefinedAdmin = _predefinedAdminEmails
              .any((email) => email.toLowerCase().trim() == userEmail);
          
          // تحديد إذا كان المشرف بناءً على أي من الطرق السابقة
          _isAdmin = hasAdminField || hasAdminRole || isPredefinedAdmin;
          
          print('🔍 === نتائج التحقق من صلاحية المشرف ===');
          print('   📧 البريد الإلكتروني: $userEmail');
          print('   🗂️ hasAdminField (من Firestore): $hasAdminField');
          print('   👤 hasAdminRole (من Firestore): $hasAdminRole');
          print('   👑 isPredefinedAdmin (من القائمة): $isPredefinedAdmin');
          print('   ✅ النتيجة النهائية isAdmin: $_isAdmin');
          print('🔚 === نهاية النتائج ===');
          
          // ============================================
          // 📝 تحديث Firestore إذا كان مشرفاً ولم يكن مسجل
          // ============================================
          if (_isAdmin && !hasAdminField) {
            print('📝 تحديث حقل isAdmin في Firestore إلى true');
            try {
              await _firestore.collection('users').doc(userId).update({
                'isAdmin': true,
                'role': 'admin',
                'adminSince': FieldValue.serverTimestamp(),
                'updatedAt': FieldValue.serverTimestamp(),
              });
              
              // تحديث البيانات المحلية
              _userData?['isAdmin'] = true;
              _userData?['role'] = 'admin';
              
              print('✅ تم تحديث صلاحية المشرف في Firestore');
            } catch (updateError) {
              print('⚠️ تحذير: لم يتم تحديث Firestore: $updateError');
            }
          }
          
          // ============================================
          // 📝 إضافة حقل isAdmin إذا لم يكن موجوداً أصلاً
          // ============================================
          if (!data.containsKey('isAdmin')) {
            print('📝 إضافة حقل isAdmin جديد في Firestore');
            try {
              await _firestore.collection('users').doc(userId).update({
                'isAdmin': _isAdmin,
                'updatedAt': FieldValue.serverTimestamp(),
              });
              print('✅ تم إضافة حقل isAdmin جديد');
            } catch (updateError) {
              print('⚠️ تحذير: لم يتم إضافة الحقل: $updateError');
            }
          }

          // ✅ إذا كان المستخدم مشرفاً، تأكد من تفعيل الإشعارات وحفظ التوكن
          if (_isAdmin) {
            await NotificationService.initialize();
          }
        } else {
          print('⚠️ بيانات المستخدم ليست خريطة صالحة');
        }
      } else {
        print('⚠️ لم يتم العثور على مستند المستخدم، سيتم إنشاء واحد جديد');
        // إذا لم يكن للمستخدم سجل، قم بإنشاء واحد
        await _createUserDocument(userId);
        
        // تحقق إذا كان البريد الإلكتروني في قائمة المشرفين
        final String userEmail = _currentUser?.email?.toLowerCase().trim() ?? '';
        final bool isPredefinedAdmin = _predefinedAdminEmails
            .any((email) => email.toLowerCase().trim() == userEmail);
        
        _userData = {
          'uid': userId,
          'name': _currentUser?.displayName ?? _currentUser?.email?.split('@')[0] ?? 'مستخدم',
          'email': _currentUser?.email,
          'phone': '',
          'address': '',
          'isAdmin': isPredefinedAdmin,
          'role': isPredefinedAdmin ? 'admin' : 'user',
          'createdAt': DateTime.now(),
          'lastLogin': DateTime.now(),
        };
        _isAdmin = isPredefinedAdmin;
        
        print('📝 تم إنشاء مستند جديد للمستخدم');
        print('   👑 صلاحية المشرف: $_isAdmin');
        print('   👤 الدور: ${isPredefinedAdmin ? "admin" : "user"}');
      }
      
      print('✅ تم تحميل بيانات المستخدم بنجاح');
      
    } catch (error) {
      print('❌ خطأ في تحميل بيانات المستخدم: $error');
      _userData = null;
      _isAdmin = false;
      
      // إعادة المحاولة بعد ثانية
      await Future.delayed(Duration(seconds: 1));
      if (_currentUser != null) {
        await _loadUserData(_currentUser!.uid);
      }
    } finally {
      _isLoading = false;
      _isUserDataLoaded = true;
      notifyListeners();
    }
  }

  // إنشاء مستند مستخدم جديد
  Future<void> _createUserDocument(String userId) async {
    try {
      final String userEmail = _currentUser?.email?.toLowerCase().trim() ?? '';
      final bool isPredefinedAdmin = _predefinedAdminEmails
          .any((email) => email.toLowerCase().trim() == userEmail);
      
      print('📝 إنشاء مستند مستخدم جديد:');
      print('   📧 البريد الإلكتروني: $userEmail');
      print('   👑 مشرف مسبقاً: $isPredefinedAdmin');
      
      await _firestore.collection('users').doc(userId).set({
        'uid': userId,
        'name': _currentUser?.displayName ?? _currentUser?.email?.split('@')[0] ?? 'مستخدم',
        'email': _currentUser?.email,
        'phone': '',
        'address': '',
        'isAdmin': isPredefinedAdmin,
        'role': isPredefinedAdmin ? 'admin' : 'user',
        'createdAt': FieldValue.serverTimestamp(),
        'lastLogin': FieldValue.serverTimestamp(),
        if (isPredefinedAdmin) 'adminSince': FieldValue.serverTimestamp(),
      });
      
      print('✅ تم إنشاء مستند المستخدم بنجاح');
    } catch (error) {
      print('❌ خطأ في إنشاء مستند المستخدم: $error');
      rethrow;
    }
  }

  // ============ دوال المصادقة الأساسية ============

  // تسجيل الدخول
  Future<User?> login(String email, String password) async {
    try {
      print('🔐 محاولة تسجيل دخول: $email');
      
      _isLoading = true;
      notifyListeners();

      UserCredential userCredential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      print('✅ تسجيل الدخول ناجح');
      
      // تحديث وقت آخر تسجيل دخول
      await _firestore.collection('users').doc(userCredential.user!.uid).update({
        'lastLogin': FieldValue.serverTimestamp(),
      });

      // تحميل بيانات المستخدم الجديدة
      await _loadUserData(userCredential.user!.uid);

      // ✅ تفعيل الإشعارات للمستخدم (خاصة إذا كان مشرفاً)
      await NotificationService.initialize();

      // طباعة معلومات التصحيح
      print('🎯 معلومات المستخدم بعد التسجيل:');
      print('   👤 الاسم: ${_userData?['name']}');
      print('   📧 البريد الإلكتروني: ${_userData?['email']}');
      print('   👑 مشرف: $_isAdmin');

      return userCredential.user;
    } on FirebaseAuthException catch (error) {
      print('❌ خطأ في تسجيل الدخول: ${error.code} - ${error.message}');
      
      String errorMessage;
      switch (error.code) {
        case 'user-not-found':
          errorMessage = 'البريد الإلكتروني غير مسجل';
          break;
        case 'wrong-password':
          errorMessage = 'كلمة المرور غير صحيحة';
          break;
        case 'invalid-email':
          errorMessage = 'بريد إلكتروني غير صالح';
          break;
        case 'user-disabled':
          errorMessage = 'هذا الحساب معطل';
          break;
        case 'too-many-requests':
          errorMessage = 'محاولات كثيرة جدًا، حاول لاحقًا';
          break;
        default:
          errorMessage = 'حدث خطأ أثناء تسجيل الدخول';
      }
      
      throw AuthException(errorMessage);
    } catch (error) {
      print('❌ خطأ غير متوقع في تسجيل الدخول: $error');
      throw AuthException('حدث خطأ غير متوقع');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // إنشاء حساب جديد
  Future<User?> signup({
    required String email,
    required String password,
    required String name,
    required String phone,
  }) async {
    try {
      print('📝 محاولة إنشاء حساب جديد: $email');
      
      _isLoading = true;
      notifyListeners();

      // إنشاء المستخدم في Firebase Auth
      UserCredential userCredential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      print('✅ إنشاء الحساب ناجح في Firebase Auth');

      // تحديث اسم العرض
      await userCredential.user!.updateDisplayName(name);

      // تحقق إذا كان البريد في قائمة المشرفين
      final bool isPredefinedAdmin = _predefinedAdminEmails
          .any((adminEmail) => adminEmail.toLowerCase().trim() == email.toLowerCase().trim());

      print('🔍 تحقق صلاحية المشرف: $isPredefinedAdmin');

      // إنشاء مستند المستخدم في Firestore
      await _firestore.collection('users').doc(userCredential.user!.uid).set({
        'uid': userCredential.user!.uid,
        'name': name,
        'email': email.trim(),
        'phone': phone,
        'address': '',
        'isAdmin': isPredefinedAdmin,
        'role': isPredefinedAdmin ? 'admin' : 'user',
        'createdAt': FieldValue.serverTimestamp(),
        'lastLogin': FieldValue.serverTimestamp(),
        if (isPredefinedAdmin) 'adminSince': FieldValue.serverTimestamp(),
      });

      print('✅ تم إنشاء مستند المستخدم في Firestore');

      // تحميل بيانات المستخدم
      await _loadUserData(userCredential.user!.uid);

      // ✅ تفعيل الإشعارات للحساب الجديد
      await NotificationService.initialize();

      return userCredential.user;
    } on FirebaseAuthException catch (error) {
      print('❌ خطأ في إنشاء الحساب: ${error.code} - ${error.message}');
      
      String errorMessage;
      switch (error.code) {
        case 'email-already-in-use':
          errorMessage = 'البريد الإلكتروني مسجل مسبقًا';
          break;
        case 'invalid-email':
          errorMessage = 'بريد إلكتروني غير صالح';
          break;
        case 'operation-not-allowed':
          errorMessage = 'عملية غير مسموحة';
          break;
        case 'weak-password':
          errorMessage = 'كلمة المرور ضعيفة، يجب أن تكون 6 أحرف على الأقل';
          break;
        default:
          errorMessage = 'حدث خطأ أثناء إنشاء الحساب';
      }
      
      throw AuthException(errorMessage);
    } catch (error) {
      print('❌ خطأ غير متوقع في إنشاء الحساب: $error');
      throw AuthException('حدث خطأ غير متوقع');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // تسجيل الخروج
  Future<void> logout() async {
    try {
      print('🚪 محاولة تسجيل خروج');
      
      _isLoading = true;
      notifyListeners();

      // ✅ إزالة التوكن قبل تسجيل الخروج
      await NotificationService.removeToken();

      await _auth.signOut();
      
      _resetUserData();
      
      print('✅ تسجيل الخروج ناجح');
    } catch (error) {
      print('❌ خطأ في تسجيل الخروج: $error');
      throw AuthException('حدث خطأ أثناء تسجيل الخروج');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // إعادة تعيين كلمة المرور
  Future<void> resetPassword(String email) async {
    try {
      print('🔑 محاولة إعادة تعيين كلمة المرور: $email');
      
      _isLoading = true;
      notifyListeners();

      await _auth.sendPasswordResetEmail(email: email.trim());

      _isLoading = false;
      notifyListeners();
    } on FirebaseAuthException catch (error) {
      _isLoading = false;
      notifyListeners();
      
      String errorMessage;
      switch (error.code) {
        case 'user-not-found':
          errorMessage = 'البريد الإلكتروني غير مسجل';
          break;
        case 'invalid-email':
          errorMessage = 'بريد إلكتروني غير صالح';
          break;
        default:
          errorMessage = 'حدث خطأ أثناء إعادة تعيين كلمة المرور';
      }
      
      throw AuthException(errorMessage);
    } catch (error) {
      _isLoading = false;
      notifyListeners();
      throw AuthException('حدث خطأ غير متوقع');
    }
  }

  // تحديث بيانات المستخدم
  Future<void> updateUserProfile({
    String? name,
    String? phone,
    String? address,
  }) async {
    try {
      if (_currentUser == null) {
        throw AuthException('يجب تسجيل الدخول أولاً');
      }

      _isLoading = true;
      notifyListeners();

      Map<String, dynamic> updates = {};
      
      if (name != null && name.isNotEmpty) {
        updates['name'] = name;
        await _currentUser!.updateDisplayName(name);
      }
      
      if (phone != null && phone.isNotEmpty) {
        updates['phone'] = phone;
      }
      
      if (address != null && address.isNotEmpty) {
        updates['address'] = address;
      }

      if (updates.isNotEmpty) {
        await _firestore
            .collection('users')
            .doc(_currentUser!.uid)
            .update(updates);

        // إعادة تحميل بيانات المستخدم
        await _loadUserData(_currentUser!.uid);
      }
    } catch (error) {
      print('❌ خطأ في تحديث الملف الشخصي: $error');
      throw AuthException('حدث خطأ أثناء تحديث الملف الشخصي');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // تغيير كلمة المرور
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      if (_currentUser == null) {
        throw AuthException('يجب تسجيل الدخول أولاً');
      }

      _isLoading = true;
      notifyListeners();

      // إعادة المصادقة للمستخدم الحالي
      AuthCredential credential = EmailAuthProvider.credential(
        email: _currentUser!.email!,
        password: currentPassword,
      );

      await _currentUser!.reauthenticateWithCredential(credential);
      await _currentUser!.updatePassword(newPassword);
    } on FirebaseAuthException catch (error) {
      String errorMessage;
      switch (error.code) {
        case 'wrong-password':
          errorMessage = 'كلمة المرور الحالية غير صحيحة';
          break;
        case 'weak-password':
          errorMessage = 'كلمة المرور الجديدة ضعيفة';
          break;
        default:
          errorMessage = 'حدث خطأ أثناء تغيير كلمة المرور';
      }
      throw AuthException(errorMessage);
    } catch (error) {
      throw AuthException('حدث خطأ غير متوقع');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // التحقق من صلاحية المشرف
  Future<void> checkAdminStatus() async {
    try {
      if (_currentUser == null) return;

      DocumentSnapshot userDoc = await _firestore
          .collection('users')
          .doc(_currentUser!.uid)
          .get();

      if (userDoc.exists) {
        final data = userDoc.data();
        if (data != null && data is Map<String, dynamic>) {
          _isAdmin = (data['isAdmin'] == true);
          notifyListeners();
        }
      }
    } catch (error) {
      print('❌ خطأ في التحقق من صلاحية المشرف: $error');
    }
  }

  // ============ دوال إدارة الطلبات ============

  // إنشاء طلب جديد
  Future<void> createOrder(List<Map<String, dynamic>> cartItems, {
    String? address,
    String? notes,
    String paymentMethod = 'نقدي',
  }) async {
    try {
      if (_currentUser == null) {
        throw AuthException('يجب تسجيل الدخول أولاً');
      }

      _isLoading = true;
      notifyListeners();

      // حساب الإجمالي
      double total = 0;
      for (var item in cartItems) {
        total += (item['price'] as double) * (item['quantity'] as int);
      }

      // إنشاء الطلب في Firestore والحصول على مرجع الطلب
      DocumentReference orderRef = await _firestore.collection('orders').add({
        'userId': _currentUser!.uid,
        'userName': _userData?['name'] ?? 'مستخدم',
        'userEmail': _userData?['email'] ?? '',
        'userPhone': _userData?['phone'] ?? '',
        'items': cartItems,
        'total': total,
        'address': address ?? _userData?['address'] ?? '',
        'notes': notes ?? '',
        'paymentMethod': paymentMethod,
        'status': 'جديد',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      print('✅ تم إنشاء طلب جديد: ${orderRef.id}');

      // ✅ إنشاء إشعار للمشرف عند إنشاء طلب جديد
      try {
        await _firestore.collection('admin_notifications').add({
          'type': 'new_order',
          'title': 'طلب جديد',
          'message': 'قام ${_userData?['name'] ?? 'مستخدم'} بإنشاء طلب جديد',
          'orderId': orderRef.id,
          'orderData': {
            'total': total,
            'userName': _userData?['name'] ?? 'مستخدم',
            'userPhone': _userData?['phone'] ?? '',
            'itemsCount': cartItems.length,
          },
          'userid': _currentUser!.uid, // ✅ استخدم userid بدلاً من userId
          'read': false,
          'createdAt': FieldValue.serverTimestamp(),
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        });
        
        print('📢 تم إنشاء إشعار للمشرف للطلب الجديد: ${orderRef.id}');
      } catch (e) {
        print('⚠️ خطأ في إنشاء إشعار للمشرف: $e');
        // لا نرمي الخطأ هنا لأن إنشاء الطلب تم بنجاح
      }

    } catch (error) {
      print('❌ خطأ في إنشاء الطلب: $error');
      throw AuthException('حدث خطأ أثناء إنشاء الطلب');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // ============ دوال إلغاء الطلبات ============

  // إلغاء الطلب - للمستخدم العادي (يمكنه إلغاء طلبه الخاص)
  Future<void> cancelOrderAsUser(String orderId, {String? reason}) async {
    try {
      if (_currentUser == null) {
        throw AuthException('يجب تسجيل الدخول أولاً');
      }

      _isLoading = true;
      notifyListeners();

      // جلب بيانات الطلب
      DocumentSnapshot orderDoc = await _firestore
          .collection('orders')
          .doc(orderId)
          .get();

      if (!orderDoc.exists) {
        throw AuthException('الطلب غير موجود');
      }

      final data = orderDoc.data();
      if (data == null || data is! Map<String, dynamic>) {
        throw AuthException('بيانات الطلب غير صالحة');
      }

      Map<String, dynamic> orderData = data;

      // التحقق من أن الطلب يخص المستخدم الحالي
      if (orderData['userId'] != _currentUser!.uid) {
        throw AuthException('غير مسموح لك بإلغاء هذا الطلب');
      }

      // التحقق من حالة الطلب (يجب أن يكون في حالات يمكن إلغاؤها)
      final String currentStatus = orderData['status'] ?? 'جديد';
      final List<String> allowedStatusesForUser = ['جديد', 'قيد التجهيز'];
      
      if (!allowedStatusesForUser.contains(currentStatus)) {
        throw AuthException('لا يمكن إلغاء الطلب في حالته الحالية');
      }

      // تحديث حالة الطلب
      await _firestore.collection('orders').doc(orderId).update({
        'status': 'ملغي',
        'cancelledAt': FieldValue.serverTimestamp(),
        'cancelledBy': _currentUser!.uid,
        'cancelledReason': reason ?? 'تم الإلغاء من قبل المستخدم',
        'updatedAt': FieldValue.serverTimestamp(),
      });

      print('✅ تم إلغاء الطلب بنجاح: $orderId');

      // ✅ إنشاء إشعار للمشرف عند إلغاء الطلب
      try {
        await _firestore.collection('admin_notifications').add({
          'type': 'order_cancelled',
          'title': 'إلغاء طلب',
          'message': 'قام ${_userData?['name'] ?? 'مستخدم'} بإلغاء الطلب',
          'orderId': orderId,
          'orderData': {
            'total': orderData['total'] ?? 0,
            'userName': orderData['userName'] ?? 'مستخدم',
            'userPhone': orderData['userPhone'] ?? '',
            'itemsCount': (orderData['items'] as List).length,
          },
          'userid': _currentUser!.uid, // ✅ استخدم userid بدلاً من userId
          'cancelledReason': reason ?? 'تم الإلغاء من قبل المستخدم',
          'read': false,
          'createdAt': FieldValue.serverTimestamp(),
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        });
        
        print('📢 تم إنشاء إشعار للمشرف عن إلغاء الطلب: $orderId');
      } catch (e) {
        print('⚠️ خطأ في إنشاء إشعار للمشرف: $e');
      }

    } catch (error) {
      print('❌ خطأ في إلغاء الطلب: $error');
      throw AuthException(error is AuthException 
          ? error.message 
          : 'حدث خطأ أثناء إلغاء الطلب');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // إلغاء الطلب - للمشرف (يمكنه إلغاء أي طلب)
  Future<void> cancelOrderAsAdmin(String orderId, {String? reason}) async {
    try {
      if (_currentUser == null) {
        throw AuthException('يجب تسجيل الدخول أولاً');
      }

      if (!_isAdmin) {
        throw AuthException('غير مصرح لك بإلغاء الطلبات');
      }

      _isLoading = true;
      notifyListeners();

      // جلب بيانات الطلب
      DocumentSnapshot orderDoc = await _firestore
          .collection('orders')
          .doc(orderId)
          .get();

      if (!orderDoc.exists) {
        throw AuthException('الطلب غير موجود');
      }

      final data = orderDoc.data();
      if (data == null || data is! Map<String, dynamic>) {
        throw AuthException('بيانات الطلب غير صالحة');
      }

      Map<String, dynamic> orderData = data;
      final String currentStatus = orderData['status'] ?? 'جديد';

      // التحقق من أن الطلب ليس ملغى بالفعل
      if (currentStatus == 'ملغي') {
        throw AuthException('الطلب ملغي بالفعل');
      }

      // المشرف يمكنه إلغاء أي طلب في أي حالة (ماعدا المكتمل)
      if (currentStatus == 'مكتمل') {
        throw AuthException('لا يمكن إلغاء طلب مكتمل');
      }

      await _firestore.collection('orders').doc(orderId).update({
        'status': 'ملغي',
        'cancelledAt': FieldValue.serverTimestamp(),
        'cancelledBy': _currentUser!.uid,
        'cancelledReason': reason ?? 'تم الإلغاء من قبل المشرف',
        'updatedBy': _currentUser!.uid,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      print('✅ تم إلغاء الطلب بواسطة المشرف: $orderId');
      
      // إضافة سجل في تاريخ الطلب
      await _addOrderHistoryLog(orderId, 'تم إلغاء الطلب بواسطة المشرف');

      // ✅ إنشاء إشعار للمشرف (ملاحظة داخلية)
      try {
        await _firestore.collection('admin_notifications').add({
          'type': 'order_cancelled_admin',
          'title': 'إلغاء طلب بواسطة المشرف',
          'message': 'تم إلغاء الطلب بواسطة المشرف ${_userData?['name'] ?? 'مشرف'}',
          'orderId': orderId,
          'orderData': {
            'total': orderData['total'] ?? 0,
            'userName': orderData['userName'] ?? 'مستخدم',
            'userPhone': orderData['userPhone'] ?? '',
            'itemsCount': (orderData['items'] as List).length,
          },
          'userid': _currentUser!.uid, // ✅ استخدم userid بدلاً من userId
          'cancelledReason': reason ?? 'تم الإلغاء من قبل المشرف',
          'cancelledBy': 'admin',
          'read': false,
          'createdAt': FieldValue.serverTimestamp(),
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        });
        
        print('📢 تم إنشاء إشعار عن إلغاء الطلب بواسطة المشرف: $orderId');
      } catch (e) {
        print('⚠️ خطأ في إنشاء إشعار للمشرف: $e');
      }

    } catch (error) {
      print('❌ خطأ في إلغاء الطلب (مشرف): $error');
      throw AuthException(error is AuthException 
          ? error.message 
          : 'حدث خطأ أثناء إلغاء الطلب');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // تحديث حالة الطلب - للمشرف فقط
  Future<void> updateOrderStatus(String orderId, String newStatus, 
      {String? notes}) async {
    try {
      if (_currentUser == null || !_isAdmin) {
        throw AuthException('غير مصرح لك بتحديث حالة الطلب');
      }

      _isLoading = true;
      notifyListeners();

      // قائمة الحالات المسموح بها
      final List<String> allowedStatuses = [
        'جديد', 'قيد التجهيز', 'في الطريق', 'تم التسليم', 'مكتمل', 'ملغي'
      ];

      if (!allowedStatuses.contains(newStatus)) {
        throw AuthException('حالة الطلب غير صالحة');
      }

      await _firestore.collection('orders').doc(orderId).update({
        'status': newStatus,
        'updatedBy': _currentUser!.uid,
        'updatedAt': FieldValue.serverTimestamp(),
        if (notes != null && notes.isNotEmpty) 'adminNotes': notes,
      });

      // إضافة سجل في تاريخ الطلب
      await _addOrderHistoryLog(orderId, 'تم تغيير الحالة إلى: $newStatus');

      print('✅ تم تحديث حالة الطلب: $orderId -> $newStatus');

    } catch (error) {
      print('❌ خطأ في تحديث حالة الطلب: $error');
      throw AuthException('حدث خطأ أثناء تحديث حالة الطلب');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // دالة مساعدة: إضافة سجل في تاريخ الطلب
  Future<void> _addOrderHistoryLog(String orderId, String action) async {
    try {
      await _firestore
          .collection('orders')
          .doc(orderId)
          .collection('history')
          .add({
            'action': action,
            'userId': _currentUser!.uid,
            'userName': _userData?['name'] ?? 'مشرف',
            'timestamp': FieldValue.serverTimestamp(),
          });
    } catch (error) {
      print('⚠️ خطأ في إضافة سجل التاريخ: $error');
    }
  }

  // دالة واحدة لاستخدامها من الواجهة (تختار المناسبة تلقائياً)
  Future<void> cancelOrder(String orderId, {String? reason, bool isAdmin = false}) async {
    if (isAdmin) {
      return await cancelOrderAsAdmin(orderId, reason: reason);
    } else {
      return await cancelOrderAsUser(orderId, reason: reason);
    }
  }

  // جلب حالة الطلب لمعرفة إذا كان يمكن إلغاؤه
  Future<Map<String, dynamic>> getOrderCancellableStatus(String orderId) async {
    try {
      DocumentSnapshot orderDoc = await _firestore
          .collection('orders')
          .doc(orderId)
          .get();

      if (!orderDoc.exists) {
        return {'cancellable': false, 'message': 'الطلب غير موجود'};
      }

      final data = orderDoc.data();
      if (data == null || data is! Map<String, dynamic>) {
        return {'cancellable': false, 'message': 'بيانات الطلب غير صالحة'};
      }

      Map<String, dynamic> orderData = data;
      final String status = orderData['status'] ?? 'جديد';
      final String userId = orderData['userId'] ?? '';

      // حالات يمكن للمستخدم إلغاؤها
      final List<String> userCancellableStatuses = ['جديد', 'قيد التجهيز'];
      
      // حالات يمكن للمشرف إلغاؤها (أي حالة غير "مكتمل" أو "ملغي")
      final List<String> adminNonCancellableStatuses = ['مكتمل', 'ملغي'];

      bool isCancellableByUser = userCancellableStatuses.contains(status) 
          && userId == _currentUser?.uid;
      
      bool isCancellableByAdmin = _isAdmin 
          && !adminNonCancellableStatuses.contains(status);

      return {
        'cancellable': isCancellableByUser || isCancellableByAdmin,
        'status': status,
        'userId': userId,
        'message': isCancellableByUser ? 'يمكن إلغاء الطلب'
            : isCancellableByAdmin ? 'يمكن إلغاء الطلب (صلاحية مشرف)'
            : 'لا يمكن إلغاء الطلب',
      };

    } catch (error) {
      print('❌ خطأ في التحقق من حالة الإلغاء: $error');
      return {'cancellable': false, 'message': 'حدث خطأ في التحقق'};
    }
  }

  // ============ دوال مساعدة ============

  // جلب سجل الطلب (لتتبع التغييرات)
  Stream<QuerySnapshot> getOrderHistory(String orderId) {
    return _firestore
        .collection('orders')
        .doc(orderId)
        .collection('history')
        .orderBy('timestamp', descending: true)
        .snapshots();
  }

  // جلب تفاصيل طلب معين
  Future<Map<String, dynamic>?> getOrderDetails(String orderId) async {
    try {
      DocumentSnapshot orderDoc = await _firestore
          .collection('orders')
          .doc(orderId)
          .get();

      if (orderDoc.exists) {
        final data = orderDoc.data();
        if (data != null && data is Map<String, dynamic>) {
          // التحقق من الصلاحيات (المستخدم العادي يمكنه رؤية طلبه فقط، المشرف يرى الكل)
          if (_isAdmin || data['userId'] == _currentUser?.uid) {
            return data;
          } else {
            throw AuthException('غير مصرح لك بمشاهدة هذا الطلب');
          }
        }
      }
      return null;
    } catch (error) {
      print('❌ خطأ في جلب تفاصيل الطلب: $error');
      throw AuthException('حدث خطأ في جلب تفاصيل الطلب');
    }
  }

  // دالة للحصول على إحصائيات الطلبات
  Future<Map<String, dynamic>> getOrderStatistics() async {
    try {
      if (_currentUser == null || !_isAdmin) {
        throw AuthException('غير مصرح لك بالوصول للإحصائيات');
      }

      final ordersQuery = await _firestore
          .collection('orders')
          .get();

      int totalOrders = 0;
      int newOrders = 0;
      int processingOrders = 0;
      int shippingOrders = 0;
      int completedOrders = 0;
      int cancelledOrders = 0;
      double totalRevenue = 0;

      for (var doc in ordersQuery.docs) {
        final data = doc.data();
        if (data != null && data is Map<String, dynamic>) {
          final String status = data['status'] ?? 'جديد';
          final double total = (data['total'] as num?)?.toDouble() ?? 0;

          totalOrders++;

          switch (status) {
            case 'جديد':
              newOrders++;
              break;
            case 'قيد التجهيز':
              processingOrders++;
              break;
            case 'في الطريق':
              shippingOrders++;
              break;
            case 'تم التسليم':
            case 'مكتمل':
              completedOrders++;
              totalRevenue += total;
              break;
            case 'ملغي':
              cancelledOrders++;
              break;
          }
        }
      }

      return {
        'totalOrders': totalOrders,
        'newOrders': newOrders,
        'processingOrders': processingOrders,
        'shippingOrders': shippingOrders,
        'completedOrders': completedOrders,
        'cancelledOrders': cancelledOrders,
        'totalRevenue': totalRevenue,
        'cancellationRate': totalOrders > 0 
            ? (cancelledOrders / totalOrders * 100).toStringAsFixed(2)
            : '0.00',
      };
    } catch (error) {
      print('❌ خطأ في جلب إحصائيات الطلبات: $error');
      return {
        'totalOrders': 0,
        'newOrders': 0,
        'processingOrders': 0,
        'shippingOrders': 0,
        'completedOrders': 0,
        'cancelledOrders': 0,
        'totalRevenue': 0,
        'cancellationRate': '0.00',
      };
    }
  }

  // الحصول على طلبات المستخدم
  Stream<QuerySnapshot> getUserOrders() {
    if (_currentUser == null) {
      return const Stream.empty();
    }

    return _firestore
        .collection('orders')
        .where('userId', isEqualTo: _currentUser!.uid)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  // الحصول على جميع الطلبات (للمشرفين)
  Stream<QuerySnapshot> getAllOrders() {
    return _firestore
        .collection('orders')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  // إعادة تحميل بيانات المستخدم
  Future<void> reloadUserData() async {
    if (_currentUser != null) {
      await _loadUserData(_currentUser!.uid);
    }
  }

  // دالة للتحقق من صلاحية المشرف لأي مستخدم
  Future<bool> checkIfUserIsAdmin(String userId) async {
    try {
      DocumentSnapshot userDoc = await _firestore
          .collection('users')
          .doc(userId)
          .get();

      if (userDoc.exists) {
        final data = userDoc.data();
        if (data != null && data is Map<String, dynamic>) {
          final bool hasAdminField = data['isAdmin'] == true;
          final String userEmail = (data['email'] as String? ?? '').toLowerCase();
          final bool isPredefinedAdmin = _predefinedAdminEmails
              .any((email) => email.toLowerCase() == userEmail);
          
          return hasAdminField || isPredefinedAdmin;
        }
      }
      return false;
    } catch (error) {
      print('❌ خطأ في التحقق من صلاحية المشرف: $error');
      return false;
    }
  }

  // دالة لتعيين مشرف جديد
  Future<void> setUserAsAdmin(String userId, bool isAdmin) async {
    try {
      await _firestore.collection('users').doc(userId).update({
        'isAdmin': isAdmin,
        'role': isAdmin ? 'admin' : 'user',
        if (isAdmin) 'adminSince': FieldValue.serverTimestamp(),
      });

      // إذا كان المستخدم الحالي، قم بتحديث الحالة
      if (userId == _currentUser?.uid) {
        _isAdmin = isAdmin;
        notifyListeners();
      }
    } catch (error) {
      print('❌ خطأ في تعيين صلاحية المشرف: $error');
      throw AuthException('حدث خطأ أثناء تعيين المشرف');
    }
  }

  // دالة لطباعة معلومات التصحيح
  void printDebugInfo() {
    print('🔍 === معلومات تصحيح AuthService ===');
    print('   👤 المستخدم الحالي: ${_currentUser?.uid}');
    print('   📧 البريد الإلكتروني: ${_currentUser?.email}');
    print('   👑 مشرف: $_isAdmin');
    print('   👤 الدور: $role');
    print('   🛒 تاجر: $isTrader');
    print('   👤 مستخدم عادي: $isUser');
    print('   📊 بيانات المستخدم محملة: $_isUserDataLoaded');
    print('   ⏳ حالة التحميل: $_isLoading');
    print('   📋 المشرفون المحددون مسبقاً: $_predefinedAdminEmails');
    if (_userData != null) {
      print('   📄 بيانات المستخدم:');
      _userData!.forEach((key, value) {
        print('      $key: $value');
      });
    }
    print('🔚 === نهاية معلومات التصحيح ===');
  }

  // الحصول على قائمة المشرفين المحددين مسبقاً
  List<String> get predefinedAdminEmails => List.from(_predefinedAdminEmails);

  // إضافة مشرف جديد إلى القائمة
  void addPredefinedAdmin(String email) {
    final trimmedEmail = email.trim().toLowerCase();
    if (!_predefinedAdminEmails.contains(trimmedEmail)) {
      _predefinedAdminEmails.add(trimmedEmail);
      // إذا كان هذا البريد للمستخدم الحالي، قم بتحديث حالة المشرف
      if (_currentUser?.email?.toLowerCase() == trimmedEmail) {
        _isAdmin = true;
        notifyListeners();
      }
    }
  }

  // إزالة مشرف من القائمة
  void removePredefinedAdmin(String email) {
    final trimmedEmail = email.trim().toLowerCase();
    _predefinedAdminEmails.remove(trimmedEmail);
    // إذا كان هذا البريد للمستخدم الحالي، قم بتحديث حالة المشرف
    if (_currentUser?.email?.toLowerCase() == trimmedEmail) {
      // تحقق إذا كان لا يزال مشرفاً من Firestore
      if (_userData?['isAdmin'] != true) {
        _isAdmin = false;
        notifyListeners();
      }
    }
  }

  // الحصول على إحصائيات المستخدمين
  Future<Map<String, dynamic>> getUserStatistics() async {
    try {
      if (!_isAdmin) {
        throw AuthException('غير مصرح لك بالوصول للإحصائيات');
      }

      final usersQuery = await _firestore.collection('users').get();
      final ordersQuery = await _firestore.collection('orders').get();

      int totalUsers = usersQuery.docs.length;
      int adminUsers = 0;
      int activeUsers = 0;
      double averageOrdersPerUser = 0;

      // حساب عدد المشرفين
      for (var user in usersQuery.docs) {
        final data = user.data();
        if (data != null && data is Map<String, dynamic>) {
          if (data['isAdmin'] == true) {
            adminUsers++;
          }
          
          // التحقق من النشاط (لديه طلبات)
          final userId = user.id;
          final hasOrders = ordersQuery.docs.any((order) {
            final orderData = order.data();
            if (orderData != null && orderData is Map<String, dynamic>) {
              return orderData['userId'] == userId;
            }
            return false;
          });
          
          if (hasOrders) {
            activeUsers++;
          }
        }
      }

      // حساب متوسط الطلبات لكل مستخدم
      if (totalUsers > 0) {
        averageOrdersPerUser = ordersQuery.docs.length / totalUsers;
      }

      return {
        'totalUsers': totalUsers,
        'adminUsers': adminUsers,
        'activeUsers': activeUsers,
        'inactiveUsers': totalUsers - activeUsers,
        'averageOrdersPerUser': averageOrdersPerUser.toStringAsFixed(2),
      };
    } catch (error) {
      print('❌ خطأ في جلب إحصائيات المستخدمين: $error');
      return {
        'totalUsers': 0,
        'adminUsers': 0,
        'activeUsers': 0,
        'inactiveUsers': 0,
        'averageOrdersPerUser': '0.00',
      };
    }
  }

  // ============ دوال جديدة لإدارة حقل isAdmin ============

  // دالة لتحديث حقل isAdmin لجميع المستخدمين الحاليين بناءً على القائمة المحددة مسبقاً
  Future<void> updateAdminFieldsForExistingUsers() async {
    try {
      if (_currentUser == null || !_isAdmin) {
        throw AuthException('غير مصرح لك بتنفيذ هذه العملية');
      }

      _isLoading = true;
      notifyListeners();

      // جلب جميع المستخدمين
      final usersQuery = await _firestore.collection('users').get();
      int updatedCount = 0;

      for (var userDoc in usersQuery.docs) {
        final userData = userDoc.data();
        
        if (userData != null && userData is Map<String, dynamic>) {
          final String userEmail = (userData['email'] as String? ?? '').toLowerCase().trim();
          
          // التحقق إذا كان البريد الإلكتروني في قائمة المشرفين المحددين مسبقًا
          final bool isPredefinedAdmin = _predefinedAdminEmails
              .any((email) => email.toLowerCase().trim() == userEmail);

          // تحديث إذا كان مشرفاً ولم يكن مسجلاً كمشرف
          if (isPredefinedAdmin && (userData['isAdmin'] != true)) {
            await _firestore.collection('users').doc(userDoc.id).update({
              'isAdmin': true,
              'role': 'admin',
              'adminSince': FieldValue.serverTimestamp(),
              'updatedAt': FieldValue.serverTimestamp(),
            });
            updatedCount++;
            print('✅ تم تحديث المستخدم: $userEmail');
          }
        }
      }

      print('✅ تم تحديث $updatedCount مستخدم كمشرفين');

    } catch (error) {
      print('❌ خطأ في تحديث حقول المشرفين: $error');
      throw AuthException('حدث خطأ أثناء تحديث حقول المشرفين');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // دالة لإضافة حقل isAdmin للمستخدمين الذين ليس لديهم هذا الحقل
  Future<void> addIsAdminFieldToAllUsers() async {
    try {
      if (_currentUser == null || !_isAdmin) {
        throw AuthException('غير مصرح لك بتنفيذ هذه العملية');
      }

      _isLoading = true;
      notifyListeners();

      final usersQuery = await _firestore.collection('users').get();
      int updatedCount = 0;

      for (var userDoc in usersQuery.docs) {
        final userData = userDoc.data();
        
        if (userData != null && userData is Map<String, dynamic>) {
          final String userEmail = (userData['email'] as String? ?? '').toLowerCase().trim();
          
          // التحقق إذا كان المشرف من القائمة
          final bool isPredefinedAdmin = _predefinedAdminEmails
              .any((email) => email.toLowerCase().trim() == userEmail);

          // إذا لم يكن الحقل isAdmin موجوداً
          if (!userData.containsKey('isAdmin')) {
            await _firestore.collection('users').doc(userDoc.id).update({
              'isAdmin': isPredefinedAdmin,
              'role': isPredefinedAdmin ? 'admin' : 'user',
              'updatedAt': FieldValue.serverTimestamp(),
            });
            updatedCount++;
            print('✅ تم إضافة حقل isAdmin للمستخدم: $userEmail');
          }
        }
      }

      print('✅ تم تحديث $updatedCount مستخدم');

    } catch (error) {
      print('❌ خطأ في إضافة حقول isAdmin: $error');
      throw AuthException('حدث خطأ أثناء إضافة حقول isAdmin');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // دالة جديدة لضمان وجود حقل isAdmin لجميع المشرفين
  Future<void> ensureAdminFieldForAllAdmins() async {
    try {
      print('🔄 بدء تحديث حقول isAdmin لجميع المستخدمين...');
      final users = await _firestore.collection('users').get();
      final batch = _firestore.batch();
      int updatedCount = 0;

      for (var doc in users.docs) {
        final data = doc.data();
        final String email = (data['email'] ?? '').toLowerCase().trim();
        final bool isAdminByEmail = _predefinedAdminEmails
            .any((e) => e.toLowerCase().trim() == email);
        final bool isAdminByRole = data['role'] == 'admin';
        final bool shouldBeAdmin = isAdminByEmail || isAdminByRole;

        if (shouldBeAdmin && data['isAdmin'] != true) {
          batch.update(doc.reference, {
            'isAdmin': true,
            'role': 'admin',
            'updatedAt': FieldValue.serverTimestamp(),
          });
          updatedCount++;
          print('✅ تم تحديث المستخدم: $email');
        } else if (!shouldBeAdmin && data['isAdmin'] == true) {
          // إذا كان هناك مستخدم لديه isAdmin ولا ينبغي أن يكون مشرفاً (حالة نادرة)
          batch.update(doc.reference, {'isAdmin': false});
          updatedCount++;
          print('⚠️ تم إزالة صلاحية المشرف عن: $email');
        }
      }

      if (updatedCount > 0) {
        await batch.commit();
        print('✅ تم تحديث $updatedCount مستخدم بنجاح.');
      } else {
        print('ℹ️ لا توجد تحديثات مطلوبة.');
      }
    } catch (error) {
      print('❌ خطأ في تحديث حقول isAdmin: $error');
    }
  }

  // دالة لجعل البريد الإلكتروني الحالي مشرفاً
  Future<void> makeCurrentUserAdmin() async {
    try {
      if (_currentUser == null) {
        throw AuthException('لا يوجد مستخدم مسجل');
      }

      final String userEmail = _currentUser!.email?.toLowerCase().trim() ?? '';
      
      // إضافة البريد إلى قائمة المشرفين المحددين مسبقاً
      if (!_predefinedAdminEmails.contains(userEmail)) {
        _predefinedAdminEmails.add(userEmail);
        print('✅ تم إضافة البريد $userEmail إلى قائمة المشرفين');
      }

      // تحديث Firestore
      await _firestore.collection('users').doc(_currentUser!.uid).update({
        'isAdmin': true,
        'role': 'admin',
        'adminSince': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // تحديث الحالة المحلية
      _isAdmin = true;
      _userData?['isAdmin'] = true;
      _userData?['role'] = 'admin';
      
      notifyListeners();
      print('✅ تم جعل المستخدم الحالي مشرفاً: $userEmail');

    } catch (error) {
      print('❌ خطأ في جعل المستخدم مشرفاً: $error');
      throw AuthException('حدث خطأ أثناء جعل المستخدم مشرفاً');
    }
  }
  
  // دالة للتحقق من حالة حقل isAdmin للمستخدم الحالي
  Future<void> checkCurrentUserAdminField() async {
    try {
      if (_currentUser == null) return;

      DocumentSnapshot userDoc = await _firestore
          .collection('users')
          .doc(_currentUser!.uid)
          .get();

      if (userDoc.exists) {
        final data = userDoc.data();
        if (data != null && data is Map<String, dynamic>) {
          print('🔍 === حالة حقل isAdmin للمستخدم الحالي ===');
          print('   📧 البريد: ${_currentUser!.email}');
          print('   👑 isAdmin موجود: ${data.containsKey('isAdmin')}');
          print('   👑 قيمة isAdmin: ${data['isAdmin']}');
          print('   👤 الدور: ${data['role']}');
          print('🔚 === نهاية التحقق ===');
        } else {
          print('⚠️ بيانات المستخدم ليست خريطة صالحة');
        }
      } else {
        print('⚠️ مستند المستخدم غير موجود');
      }
    } catch (error) {
      print('❌ خطأ في التحقق من حقل isAdmin: $error');
    }
  }

  // ============ دالة حذف الطلب للمشرف (جديدة) ============
  /// حذف الطلب نهائياً مع جميع توابعه (للمشرف فقط)
  Future<void> deleteOrderAsAdmin(String orderId) async {
    try {
      // التحقق من وجود مستخدم مسجل الدخول
      if (_currentUser == null) {
        throw AuthException('يجب تسجيل الدخول أولاً');
      }

      // التحقق من صلاحية المشرف
      if (!_isAdmin) {
        throw AuthException('غير مصرح لك بحذف الطلبات');
      }

      _isLoading = true;
      notifyListeners();

      // مرجع الطلب
      final orderRef = _firestore.collection('orders').doc(orderId);

      // التحقق من وجود الطلب قبل الحذف
      final orderDoc = await orderRef.get();
      if (!orderDoc.exists) {
        throw AuthException('الطلب غير موجود');
      }

      // استخدام batch لحذف الطلب والمجموعات الفرعية معاً
      WriteBatch batch = _firestore.batch();

      // 1. حذف مستند الطلب نفسه
      batch.delete(orderRef);

      // 2. حذف جميع المستندات في subcollection 'history'
      final historySnapshot = await orderRef.collection('history').get();
      for (var doc in historySnapshot.docs) {
        batch.delete(doc.reference);
      }

      // 3. (اختياري) حذف أي مجموعات فرعية أخرى مثل الملاحظات أو الإشعارات المرتبطة بالطلب
      // إذا كان لديك subcollections أخرى، قم بحذفها هنا

      // تنفيذ batch
      await batch.commit();

      print('✅ تم حذف الطلب بنجاح: $orderId');

      // (اختياري) إنشاء إشعار داخلي للمشرفين بأن طلباً قد حُذف
      try {
        await _firestore.collection('admin_notifications').add({
          'type': 'order_deleted',
          'title': 'حذف طلب',
          'message': 'قام المشرف ${_userData?['name'] ?? 'مشرف'} بحذف طلب',
          'orderId': orderId,
          'userid': _currentUser!.uid,
          'read': false,
          'createdAt': FieldValue.serverTimestamp(),
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        });
      } catch (e) {
        print('⚠️ فشل إنشاء إشعار الحذف: $e');
      }

    } catch (error) {
      print('❌ خطأ في حذف الطلب: $error');
      throw AuthException(error is AuthException 
          ? error.message 
          : 'حدث خطأ أثناء حذف الطلب');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}

// استثناء مخصص لأخطاء المصادقة
class AuthException implements Exception {
  final String message;
  
  AuthException(this.message);
  
  @override
  String toString() => message;
}

Future<void> _deleteUserAccount(
    BuildContext context,
    AuthService auth,
) async {
  try {
    final user = auth.currentUser;
    if (user == null) return;

    // 🔴 حذف بيانات Firestore (اختياري لكن مُهم)
    await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .delete();

    await FirebaseFirestore.instance
        .collection('favorites')
        .doc(user.uid)
        .delete();

    await FirebaseFirestore.instance
        .collection('carts')
        .doc(user.uid)
        .delete();

    // 🔴 حذف حساب Firebase Auth
    await user.delete();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('تم حذف الحساب نهائياً'),
        backgroundColor: Colors.green,
      ),
    );

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => LoginScreen()),
      (Route<dynamic> route) => false,
    );
  } catch (e) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'فشل حذف الحساب، أعد تسجيل الدخول ثم حاول مرة أخرى',
        ),
        backgroundColor: Colors.red,
      ),
    );
  }
}