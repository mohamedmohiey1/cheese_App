// lib/screens/login_screen.dart
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:ui';

import 'home_screen.dart';

// ==================== ويدجت الخلفية المتحركة (بألوان هادئة) ====================
class AnimatedGradientBackground extends StatefulWidget {
  final Widget child;
  const AnimatedGradientBackground({super.key, required this.child});

  @override
  State<AnimatedGradientBackground> createState() => _AnimatedGradientBackgroundState();
}

class _AnimatedGradientBackgroundState extends State<AnimatedGradientBackground>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Alignment> _beginAlignment;
  late Animation<Alignment> _endAlignment;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 20),
    )..repeat(reverse: true);

    _beginAlignment = TweenSequence<Alignment>([
      TweenSequenceItem(
        tween: AlignmentTween(begin: Alignment.topLeft, end: Alignment.bottomRight),
        weight: 1,
      ),
      TweenSequenceItem(
        tween: AlignmentTween(begin: Alignment.bottomRight, end: Alignment.topRight),
        weight: 1,
      ),
    ]).animate(_controller);

    _endAlignment = TweenSequence<Alignment>([
      TweenSequenceItem(
        tween: AlignmentTween(begin: Alignment.bottomRight, end: Alignment.topLeft),
        weight: 1,
      ),
      TweenSequenceItem(
        tween: AlignmentTween(begin: Alignment.topLeft, end: Alignment.bottomLeft),
        weight: 1,
      ),
    ]).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: _beginAlignment.value,
              end: _endAlignment.value,
              colors: const [
                Color.fromARGB(255, 50, 61, 63),
                Color.fromARGB(255, 37, 37, 37),
                Color.fromARGB(255, 95, 109, 91),
              ],
            ),
          ),
          child: widget.child,
        );
      },
    );
  }
}

// ==================== شاشة تسجيل الدخول مع لمبة جبنة ====================
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with TickerProviderStateMixin {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  String? _loginRole;
  bool _showPassword = false;
  bool _rememberMe = false;

  final _secureStorage = const FlutterSecureStorage();

  // متغيرات الأنيميشن
  bool _isLampOn = false;
  bool _showLoginForm = false;
  late AnimationController _lampAnimationController;
  late Animation<double> _lampScaleAnimation;
  late AnimationController _formSlideController;
  late Animation<Offset> _formSlideAnimation;

  @override
  void initState() {
    super.initState();
    _loadSavedCredentials();

    // أنيميشن المصباح (تكبير)
    _lampAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _lampScaleAnimation = Tween<double>(begin: 1.0, end: 1.5).animate(
      CurvedAnimation(parent: _lampAnimationController, curve: Curves.elasticOut),
    );

    // أنيميشن انزلاق النموذج من الأسفل
    _formSlideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _formSlideAnimation = Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero).animate(
      CurvedAnimation(parent: _formSlideController, curve: Curves.easeOutBack),
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _lampAnimationController.dispose();
    _formSlideController.dispose();
    super.dispose();
  }

  // ------------------- تحميل بيانات "تذكرني" -------------------
  Future<void> _loadSavedCredentials() async {
    final savedEmail = await _secureStorage.read(key: 'email');
    final savedPassword = await _secureStorage.read(key: 'password');
    if (savedEmail != null && savedPassword != null) {
      _emailController.text = savedEmail;
      _passwordController.text = savedPassword;
      setState(() => _rememberMe = true);
    }
  }

  // ------------------- دوال التحقق من قوة كلمة المرور -------------------
  bool hasUpperCase(String password) => password.contains(RegExp(r'[A-Z]'));
  bool hasLowerCase(String password) => password.contains(RegExp(r'[a-z]'));
  bool hasDigit(String password) => password.contains(RegExp(r'[0-9]'));
  bool hasSpecialChar(String password) =>
      password.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>]'));

  double getPasswordStrength(String password) {
    if (password.isEmpty) return 0.0;
    int strength = 0;
    if (hasUpperCase(password)) strength++;
    if (hasLowerCase(password)) strength++;
    if (hasDigit(password)) strength++;
    if (hasSpecialChar(password)) strength++;
    if (password.length >= 8) strength++;
    return strength / 5.0;
  }

  String getPasswordStrengthText(double strength) {
    if (strength < 0.4) return 'ضعيفة';
    if (strength < 0.7) return 'متوسطة';
    return 'قوية';
  }

  Color getPasswordStrengthColor(double strength) {
    if (strength < 0.4) return Colors.red;
    if (strength < 0.7) return Colors.orange;
    return Colors.green;
  }

  bool isPasswordStrong(String password) {
    return password.length >= 8 &&
        hasUpperCase(password) &&
        hasLowerCase(password) &&
        hasDigit(password) &&
        hasSpecialChar(password);
  }

  // ------------------- توليد كلمة مرور قوية -------------------
  String _generateStrongPassword() {
    const uppercase = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
    const lowercase = 'abcdefghijklmnopqrstuvwxyz';
    const digits = '0123456789';
    const special = '!@#\$%^&*()_-+={}[]|:;<>,.?/~';
    final allChars = uppercase + lowercase + digits + special;
    final random = Random();

    String password = '';
    password += uppercase[random.nextInt(uppercase.length)];
    password += lowercase[random.nextInt(lowercase.length)];
    password += digits[random.nextInt(digits.length)];
    password += special[random.nextInt(special.length)];

    for (int i = 4; i < 10; i++) {
      password += allChars[random.nextInt(allChars.length)];
    }

    List<String> chars = password.split('');
    chars.shuffle(random);
    return chars.join();
  }

  // ------------------- إنشاء كود خصم عشوائي -------------------
  String _generateDiscountCode(int length) {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final rnd = Random();
    return String.fromCharCodes(
      Iterable.generate(
        length,
        (_) => chars.codeUnitAt(rnd.nextInt(chars.length)),
      ),
    );
  }

  // ------------------- قراءة كود الخصم من Firestore -------------------
  Future<Map<String, dynamic>?> _fetchUserDiscount(String uid) async {
    try {
      final discountDoc = await FirebaseFirestore.instance
          .collection('discounts')
          .doc(uid)
          .get();

      if (discountDoc.exists) {
        final data = discountDoc.data()!;
        if (data.containsKey('discountCode')) {
          return {
            'code': data['discountCode'],
            'value': data['value'],
            'used': data['used'] ?? false,
          };
        }
      }
      return null;
    } catch (e) {
      debugPrint('⚠️ خطأ في قراءة الخصم: $e');
      return null;
    }
  }

  // ------------------- تسجيل الدخول -------------------
  Future<void> _login({required String role}) async {
    if (_emailController.text.isEmpty || _passwordController.text.isEmpty) {
      _showErrorSnackbar('الرجاء ملء جميع الحقول');
      return;
    }
    if (!_emailController.text.contains('@')) {
      _showErrorSnackbar('البريد الإلكتروني غير صالح');
      return;
    }
    if (_passwordController.text.length < 6) {
      _showErrorSnackbar('كلمة المرور يجب أن تكون 6 أحرف على الأقل');
      return;
    }

    setState(() {
      _isLoading = true;
      _loginRole = role;
    });

    try {
      final credential = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      final user = credential.user!;
      final uid = user.uid;

      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get();

      if (!userDoc.exists) {
        await FirebaseAuth.instance.signOut();
        _showErrorSnackbar('هذا الحساب غير مكتمل. يرجى إنشاء حساب جديد.');
        return;
      }

      final userData = userDoc.data()!;
      final userRole = userData['role'] ?? 'user';
      final isAdmin = userData['isAdmin'] ?? false;

      if (!isAdmin && userRole != role) {
        await FirebaseAuth.instance.signOut();
        _showErrorSnackbar(
          role == 'trader'
              ? 'هذا الحساب ليس حساب تاجر'
              : 'هذا الحساب ليس حساب مستخدم عادي',
        );
        return;
      }

      if (_rememberMe) {
        await _secureStorage.write(
            key: 'email', value: _emailController.text.trim());
        await _secureStorage.write(
            key: 'password', value: _passwordController.text.trim());
      } else {
        await _secureStorage.delete(key: 'email');
        await _secureStorage.delete(key: 'password');
      }

      await userDoc.reference.update({'lastLogin': DateTime.now()});

      final discountData = await _fetchUserDiscount(uid);

      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => HomeScreen(
              discountCode: discountData?['code'],
              discountValue: discountData?['value'],
            ),
          ),
        );
      }
    } on FirebaseAuthException catch (e) {
      _showErrorSnackbar(_getArabicErrorMessage(e.code));
    } catch (e) {
      _showErrorSnackbar('حدث خطأ غير متوقع: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _loginRole = null;
        });
      }
    }
  }

  // ------------------- دالة مساعدة لبناء محتوى الأزرار -------------------
  Widget _buildLoginButtonChild(String role) {
    if (_isLoading && _loginRole == role) {
      return const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
          ),
          SizedBox(width: 10),
          Text('جاري التحقق...', style: TextStyle(color: Colors.white)),
        ],
      );
    } else {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            role == 'user' ? Icons.person : Icons.store,
            size: 22,
            color: Colors.white,
          ),
          const SizedBox(width: 8),
          Text(
            role == 'user' ? 'تسجيل دخول كمستخدم' : 'تسجيل دخول كتاجر',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      );
    }
  }

  String _getArabicErrorMessage(String code) {
    switch (code) {
      case 'user-not-found':
        return 'المستخدم غير موجود. يرجى إنشاء حساب جديد.';
      case 'wrong-password':
        return 'كلمة المرور غير صحيحة.';
      case 'invalid-email':
        return 'البريد الإلكتروني غير صالح.';
      case 'user-disabled':
        return 'هذا الحساب معطل.';
      case 'too-many-requests':
        return 'محاولات كثيرة جدًا، حاول لاحقًا.';
      case 'network-request-failed':
        return 'خطأ في الاتصال بالشبكة.';
      default:
        return 'خطأ في تسجيل الدخول. الرجاء المحاولة مرة أخرى.';
    }
  }

  // ------------------- إنشاء حساب مستخدم عادي -------------------
  void _showSignupDialog(BuildContext context) {
    final nameController = TextEditingController();
    final phoneController = TextEditingController();
    final emailController = TextEditingController();
    final passwordController = TextEditingController();
    bool isLoading = false;
    bool showPassword = false;

    double passwordStrength = 0.0;
    String passwordStrengthText = 'ضعيفة';
    Color passwordStrengthColor = Colors.red;
    bool isStrong = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          void updatePasswordStrength(String value) {
            double strength = getPasswordStrength(value);
            String text = getPasswordStrengthText(strength);
            Color color = getPasswordStrengthColor(strength);
            bool strong = isPasswordStrong(value);
            setState(() {
              passwordStrength = strength;
              passwordStrengthText = text;
              passwordStrengthColor = color;
              isStrong = strong;
            });
          }

          void suggestStrongPassword() {
            String strongPassword = _generateStrongPassword();
            passwordController.text = strongPassword;
            updatePasswordStrength(strongPassword);
          }

          return AlertDialog(
            title: Row(
              children: [
                const Icon(Icons.person_add, color: Color(0xFFFF9800)),
                const SizedBox(width: 10),
                const Text('إنشاء حساب مستخدم'),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'الاسم الكامل',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.person),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'رقم الهاتف',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.phone),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'البريد الإلكتروني',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.email),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: passwordController,
                    obscureText: !showPassword,
                    onChanged: updatePasswordStrength,
                    decoration: InputDecoration(
                      labelText: 'كلمة المرور',
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.lock),
                      suffixIcon: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.vpn_key, color: Colors.amber),
                            onPressed: suggestStrongPassword,
                            tooltip: 'اقتراح كلمة مرور قوية',
                          ),
                          IconButton(
                            icon: Icon(showPassword
                                ? Icons.visibility_off
                                : Icons.visibility),
                            onPressed: () =>
                                setState(() => showPassword = !showPassword),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LinearProgressIndicator(
                        value: passwordStrength,
                        backgroundColor: Colors.grey[300],
                        valueColor: AlwaysStoppedAnimation(passwordStrengthColor),
                        minHeight: 6,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'قوة كلمة المرور: $passwordStrengthText',
                        style: TextStyle(
                          color: passwordStrengthColor,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'يجب أن تحتوي على: حرف كبير، حرف صغير، رقم، رمز خاص، وطول 8 أحرف فأكثر',
                        style: TextStyle(fontSize: 11, color: Colors.grey),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('إلغاء', style: TextStyle(color: Colors.grey)),
              ),
              ElevatedButton(
                onPressed: (isLoading || !isStrong)
                    ? null
                    : () async {
                        if (nameController.text.isEmpty ||
                            emailController.text.isEmpty ||
                            passwordController.text.isEmpty) {
                          _showErrorSnackbar('الرجاء ملء جميع الحقول الأساسية');
                          return;
                        }
                        if (!isStrong) {
                          _showErrorSnackbar(
                              'كلمة المرور ضعيفة. يجب أن تحتوي على حرف كبير، صغير، رقم، رمز خاص، وطول 8 أحرف فأكثر');
                          return;
                        }

                        setState(() => isLoading = true);

                        try {
                          final credential = await FirebaseAuth.instance
                              .createUserWithEmailAndPassword(
                            email: emailController.text.trim(),
                            password: passwordController.text.trim(),
                          );

                          await FirebaseFirestore.instance
                              .collection('users')
                              .doc(credential.user!.uid)
                              .set({
                            'uid': credential.user!.uid,
                            'name': nameController.text.trim(),
                            'email': emailController.text.trim(),
                            'phone': phoneController.text.trim(),
                            'role': 'user',
                            'isAdmin': false,
                            'createdAt': DateTime.now(),
                            'lastLogin': DateTime.now(),
                          });

                          final discountCode = _generateDiscountCode(8);
                          await FirebaseFirestore.instance
                              .collection('discounts')
                              .doc(credential.user!.uid)
                              .set({
                            'discountCode': discountCode,
                            'value': 5,
                            'userId': credential.user!.uid,
                            'createdAt': FieldValue.serverTimestamp(),
                            'used': false,
                          });

                          Navigator.pop(context);
                          _showSuccessSnackbar('تم إنشاء الحساب بنجاح!');

                          _emailController.text = emailController.text.trim();
                          _passwordController.text = passwordController.text.trim();

                          _login(role: 'user');
                        } on FirebaseAuthException catch (e) {
                          setState(() => isLoading = false);
                          String error;
                          if (e.code == 'email-already-in-use') {
                            error = 'البريد الإلكتروني مستخدم بالفعل';
                          } else if (e.code == 'weak-password') {
                            error = 'كلمة المرور ضعيفة جداً';
                          } else if (e.code == 'invalid-email') {
                            error = 'البريد الإلكتروني غير صالح';
                          } else {
                            error = 'حدث خطأ: ${e.message}';
                          }
                          _showErrorSnackbar(error);
                        } catch (e) {
                          setState(() => isLoading = false);
                          _showErrorSnackbar('حدث خطأ غير متوقع: $e');
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF9800),
                  foregroundColor: Colors.white,
                ),
                child: isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('إنشاء حساب'),
              ),
            ],
          );
        },
      ),
    );
  }

  // ------------------- إنشاء حساب تاجر -------------------
  void _showTraderSignupDialog(BuildContext context) {
    final nameController = TextEditingController();
    final phoneController = TextEditingController();
    final storeNameController = TextEditingController();
    final emailController = TextEditingController();
    final passwordController = TextEditingController();
    bool isLoading = false;
    bool showPassword = false;

    double passwordStrength = 0.0;
    String passwordStrengthText = 'ضعيفة';
    Color passwordStrengthColor = Colors.red;
    bool isStrong = false;

    String? selectedGovernorate;
    String? selectedActivity;

    final List<String> governorates = [
      'القاهرة', 'الجيزة', 'الإسكندرية', 'الدقهلية', 'الشرقية',
      'الغربية', 'القليوبية', 'المنوفية', 'البحيرة', 'كفر الشيخ',
      'دمياط', 'بورسعيد', 'الإسماعيلية', 'السويس', 'شمال سيناء',
      'جنوب سيناء', 'بني سويف', 'الفيوم', 'المنيا', 'أسيوط',
      'سوهاج', 'قنا', 'الأقصر', 'أسوان', 'مطروح', 'الوادي الجديد',
      'البحر الأحمر'
    ];

    final List<String> activities = [
      'محل ألبان', 'مطعم', 'سوبر ماركت', 'كافيه', 'فندق', 'مصنع', 'موزع', 'آخر'
    ];

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          void updatePasswordStrength(String value) {
            double strength = getPasswordStrength(value);
            String text = getPasswordStrengthText(strength);
            Color color = getPasswordStrengthColor(strength);
            bool strong = isPasswordStrong(value);
            setState(() {
              passwordStrength = strength;
              passwordStrengthText = text;
              passwordStrengthColor = color;
              isStrong = strong;
            });
          }

          void suggestStrongPassword() {
            String strongPassword = _generateStrongPassword();
            passwordController.text = strongPassword;
            updatePasswordStrength(strongPassword);
          }

          return AlertDialog(
            title: Row(
              children: [
                const Icon(Icons.store, color: Color(0xFFFF9800)),
                const SizedBox(width: 10),
                const Text('إنشاء حساب تاجر'),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'الاسم الكامل',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.person),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'رقم الهاتف',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.phone),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: storeNameController,
                    decoration: const InputDecoration(
                      labelText: 'اسم المحل (اختياري)',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.storefront),
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: selectedGovernorate,
                    decoration: const InputDecoration(
                      labelText: 'المحافظة (اختياري)',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.location_city),
                    ),
                    items: governorates.map((g) {
                      return DropdownMenuItem(value: g, child: Text(g));
                    }).toList(),
                    onChanged: (val) {
                      setState(() => selectedGovernorate = val);
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: selectedActivity,
                    decoration: const InputDecoration(
                      labelText: 'نوع النشاط (اختياري)',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.category),
                    ),
                    items: activities.map((a) {
                      return DropdownMenuItem(value: a, child: Text(a));
                    }).toList(),
                    onChanged: (val) {
                      setState(() => selectedActivity = val);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'البريد الإلكتروني',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.email),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: passwordController,
                    obscureText: !showPassword,
                    onChanged: updatePasswordStrength,
                    decoration: InputDecoration(
                      labelText: 'كلمة المرور',
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.lock),
                      suffixIcon: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.vpn_key, color: Colors.amber),
                            onPressed: suggestStrongPassword,
                            tooltip: 'اقتراح كلمة مرور قوية',
                          ),
                          IconButton(
                            icon: Icon(showPassword
                                ? Icons.visibility_off
                                : Icons.visibility),
                            onPressed: () =>
                                setState(() => showPassword = !showPassword),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LinearProgressIndicator(
                        value: passwordStrength,
                        backgroundColor: Colors.grey[300],
                        valueColor: AlwaysStoppedAnimation(passwordStrengthColor),
                        minHeight: 6,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'قوة كلمة المرور: $passwordStrengthText',
                        style: TextStyle(
                          color: passwordStrengthColor,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'يجب أن تحتوي على: حرف كبير، حرف صغير، رقم، رمز خاص، وطول 8 أحرف فأكثر',
                        style: TextStyle(fontSize: 11, color: Colors.grey),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('إلغاء', style: TextStyle(color: Colors.grey)),
              ),
              ElevatedButton(
                onPressed: (isLoading || !isStrong)
                    ? null
                    : () async {
                        if (nameController.text.isEmpty ||
                            emailController.text.isEmpty ||
                            passwordController.text.isEmpty) {
                          _showErrorSnackbar('الرجاء ملء جميع الحقول الأساسية');
                          return;
                        }
                        if (!isStrong) {
                          _showErrorSnackbar(
                              'كلمة المرور ضعيفة. يجب أن تحتوي على حرف كبير، صغير، رقم، رمز خاص، وطول 8 أحرف فأكثر');
                          return;
                        }

                        setState(() => isLoading = true);

                        try {
                          final credential = await FirebaseAuth.instance
                              .createUserWithEmailAndPassword(
                            email: emailController.text.trim(),
                            password: passwordController.text.trim(),
                          );

                          await FirebaseFirestore.instance
                              .collection('users')
                              .doc(credential.user!.uid)
                              .set({
                            'uid': credential.user!.uid,
                            'name': nameController.text.trim(),
                            'email': emailController.text.trim(),
                            'phone': phoneController.text.trim(),
                            'storeName': storeNameController.text.trim(),
                            'role': 'trader',
                            'isAdmin': false,
                            'purchasedKilos': 0,
                            'governorate': selectedGovernorate,
                            'activity': selectedActivity,
                            'createdAt': DateTime.now(),
                            'lastLogin': DateTime.now(),
                          });

                          Navigator.pop(context);
                          _showSuccessSnackbar('تم إنشاء حساب التاجر بنجاح!');

                          _emailController.text = emailController.text.trim();
                          _passwordController.text = passwordController.text.trim();

                          _login(role: 'trader');
                        } on FirebaseAuthException catch (e) {
                          setState(() => isLoading = false);
                          String error;
                          if (e.code == 'email-already-in-use') {
                            error = 'البريد الإلكتروني مستخدم بالفعل';
                          } else if (e.code == 'weak-password') {
                            error = 'كلمة المرور ضعيفة جداً';
                          } else if (e.code == 'invalid-email') {
                            error = 'البريد الإلكتروني غير صالح';
                          } else {
                            error = 'حدث خطأ: ${e.message}';
                          }
                          _showErrorSnackbar(error);
                        } catch (e) {
                          setState(() => isLoading = false);
                          _showErrorSnackbar('حدث خطأ غير متوقع: $e');
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF9800),
                  foregroundColor: Colors.white,
                ),
                child: isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('إنشاء حساب تاجر'),
              ),
            ],
          );
        },
      ),
    );
  }

  // ------------------- نسيت كلمة المرور -------------------
  void _showForgotPasswordDialog(BuildContext context) {
    final emailController = TextEditingController();
    bool isLoading = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.lock_reset, color: Color(0xFFFF9800)),
              const SizedBox(width: 10),
              const Text('استعادة كلمة المرور'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: emailController,
                decoration: const InputDecoration(
                  labelText: 'البريد الإلكتروني',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.email),
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'سيتم إرسال رابط لإعادة تعيين كلمة المرور.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إلغاء', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: isLoading
                  ? null
                  : () async {
                      final email = emailController.text.trim();
                      if (email.isEmpty || !email.contains('@')) {
                        _showErrorSnackbar('الرجاء إدخال بريد إلكتروني صحيح');
                        return;
                      }
                      setState(() => isLoading = true);
                      try {
                        await FirebaseAuth.instance
                            .sendPasswordResetEmail(email: email);
                        Navigator.pop(context);
                        _showSuccessSnackbar(
                            'تم إرسال رابط إعادة التعيين إلى بريدك');
                      } on FirebaseAuthException catch (e) {
                        setState(() => isLoading = false);
                        String error;
                        if (e.code == 'user-not-found') {
                          error = 'المستخدم غير موجود';
                        } else if (e.code == 'invalid-email') {
                          error = 'البريد الإلكتروني غير صالح';
                        } else {
                          error = 'خطأ في الشبكة أو الخادم';
                        }
                        _showErrorSnackbar(error);
                      } catch (e) {
                        setState(() => isLoading = false);
                        _showErrorSnackbar('حدث خطأ غير متوقع');
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF9800),
                foregroundColor: Colors.white,
              ),
              child: isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('إرسال'),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------- Snackbars -------------------
  void _showErrorSnackbar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red[700],
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  void _showSuccessSnackbar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green[700],
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  // ------------------- ويدجت المصباح/الجبنة -------------------
  Widget _buildLamp() {
    return GestureDetector(
      onTap: () async {
        if (_isLampOn) return;
        setState(() {
          _isLampOn = true;
        });
        // تشغيل أنيميشن التكبير
        await _lampAnimationController.forward();
        // بعد الأنيميشن، نبدأ إظهار النموذج
        setState(() {
          _showLoginForm = true;
        });
        _formSlideController.forward();
      },
      child: AnimatedBuilder(
        animation: _lampAnimationController,
        builder: (context, child) {
          return Transform.scale(
            scale: _lampScaleAnimation.value,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.amber.shade300,
                boxShadow: [
                  BoxShadow(
                    color: Colors.amber.withOpacity(_isLampOn ? 0.6 : 0.2),
                    blurRadius: _isLampOn ? 30 : 10,
                    spreadRadius: _isLampOn ? 10 : 2,
                  ),
                ],
                image: const DecorationImage(
                  image: AssetImage('assets/icons/cheese_icon.jpeg'),
                  fit: BoxFit.cover,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ======================= تخطيط الموبايل المعدل =======================
  Widget _buildMobileLayout() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // إذا لم يكن المصباح مضاءً، نعرض المصباح فقط
        if (!_showLoginForm) ...[
          const SizedBox(height: 50),
          _buildLamp(),
          const SizedBox(height: 40),
          const Text(
            'MO cheese',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const Text(
            'اضغط على الجبنة للبدء',
            style: TextStyle(fontSize: 16, color: Colors.white70),
          ),
        ] else ...[
          // عند إضاءة المصباح، نعرض النموذج مع أنيميشن انزلاق
          SlideTransition(
            position: _formSlideAnimation,
            child: _buildLoginCard(),
          ),
        ],
      ],
    );
  }

  // ======================= تخطيط الويب المُحسَّن المعدل =======================
  Widget _buildWebLayout() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // الجانب الأيسر: معلومات عن التطبيق
        Expanded(
          flex: 1,
          child: Container(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'مرحباً بك في',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w300, color: Colors.white),
                ),
                const Text(
                  'MO cheese',
                  style: TextStyle(
                    fontSize: 48,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    shadows: [Shadow(blurRadius: 10, color: Colors.black26)],
                  ),
                ),
                const SizedBox(height: 30),
                const Text(
                  'تطبيق متكامل لشراء أجود أنواع الجبنة',
                  style: TextStyle(fontSize: 18, color: Colors.white70),
                ),
                const SizedBox(height: 50),
                _buildFeatureItem(
                  icon: Icons.verified,
                  text: 'منتجات طازجة يومياً',
                  iconColor: Colors.white,
                  textColor: Colors.white,
                ),
                const SizedBox(height: 20),
                _buildFeatureItem(
                  icon: Icons.local_shipping,
                  text: 'توصيل سريع وآمن',
                  iconColor: Colors.white,
                  textColor: Colors.white,
                ),
                const SizedBox(height: 20),
                _buildFeatureItem(
                  icon: Icons.credit_card,
                  text: 'طرق دفع متنوعة',
                  iconColor: Colors.white,
                  textColor: Colors.white,
                ),
                const SizedBox(height: 20),
                _buildFeatureItem(
                  icon: Icons.discount,
                  text: 'خصومات حصرية للأعضاء',
                  iconColor: Colors.white,
                  textColor: Colors.white,
                ),
              ],
            ),
          ),
        ),
        // الجانب الأيمن: بطاقة تسجيل الدخول بتأثير زجاجي (تظهر بعد النقر على المصباح)
        Expanded(
          flex: 1,
          child: Center(
            child: Container(
              width: 450,
              margin: const EdgeInsets.symmetric(vertical: 20),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: Container(
                    padding: const EdgeInsets.all(32),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.85),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.2),
                          blurRadius: 20,
                          spreadRadius: 5,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: !_showLoginForm
                        ? Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _buildLamp(),
                              const SizedBox(height: 30),
                              const Text(
                                'اضغط على الجبنة للدخول',
                                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
                              ),
                            ],
                          )
                        : SlideTransition(
                            position: _formSlideAnimation,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                // شعار صغير
                                Container(
                                  width: 80,
                                  height: 80,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Colors.white,
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.amber.withOpacity(0.3),
                                        blurRadius: 8,
                                      ),
                                    ],
                                    image: const DecorationImage(
                                      image: AssetImage('assets/icons/cheese_icon.jpeg'),
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 20),
                                const Text(
                                  'تسجيل الدخول',
                                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 30),
                                _buildLoginCard(),
                                const SizedBox(height: 20),
                                const Text(
                                  '© 2024 MO for cheese',
                                  style: TextStyle(color: Colors.grey, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ======================= بطاقة تسجيل الدخول (مشتركة) =======================
  Widget _buildLoginCard() {
    return Container(
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 15,
            spreadRadius: 5,
          ),
        ],
      ),
      child: Column(
        children: [
          // البريد الإلكتروني
          TextFormField(
            controller: _emailController,
            decoration: InputDecoration(
              labelText: 'البريد الإلكتروني',
              prefixIcon: Icon(Icons.email_outlined, color: Colors.amber[700]),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: Colors.grey[300]!),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: Colors.amber[700]!),
              ),
              filled: true,
              fillColor: Colors.grey[50],
            ),
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 20),

          // كلمة المرور
          TextFormField(
            controller: _passwordController,
            obscureText: !_showPassword,
            decoration: InputDecoration(
              labelText: 'كلمة المرور',
              prefixIcon: Icon(Icons.lock_outline, color: Colors.amber[700]),
              suffixIcon: IconButton(
                icon: Icon(
                  _showPassword ? Icons.visibility_off : Icons.visibility,
                  color: Colors.amber[700],
                ),
                onPressed: () => setState(() => _showPassword = !_showPassword),
              ),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: Colors.grey[300]!),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: Colors.amber[700]!),
              ),
              filled: true,
              fillColor: Colors.grey[50],
            ),
            textInputAction: TextInputAction.done,
          ),
          const SizedBox(height: 10),

          // تذكرني
          Row(
            children: [
              Checkbox(
                value: _rememberMe,
                activeColor: Colors.amber[700],
                onChanged: (value) => setState(() => _rememberMe = value!),
              ),
              const Text('تذكرني'),
            ],
          ),
          const SizedBox(height: 20),

          // زر المستخدم العادي
          SizedBox(
            width: double.infinity,
            height: 55,
            child: ElevatedButton(
              onPressed: _isLoading ? null : () => _login(role: 'user'),
              style: ButtonStyle(
                shape: MaterialStateProperty.all(
                  RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                ),
                elevation: MaterialStateProperty.all(6),
                padding: MaterialStateProperty.all(EdgeInsets.zero),
                backgroundColor: MaterialStateProperty.all(Colors.transparent),
              ),
              child: Ink(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFFC107), Color(0xFFFF9800)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.orange.withOpacity(0.4),
                      offset: const Offset(0, 4),
                      blurRadius: 8,
                    ),
                  ],
                ),
                child: Container(
                  alignment: Alignment.center,
                  child: _buildLoginButtonChild('user'),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // زر التاجر
          SizedBox(
            width: double.infinity,
            height: 55,
            child: ElevatedButton(
              onPressed: _isLoading ? null : () => _login(role: 'trader'),
              style: ButtonStyle(
                shape: MaterialStateProperty.all(
                  RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                ),
                elevation: MaterialStateProperty.all(6),
                padding: MaterialStateProperty.all(EdgeInsets.zero),
                backgroundColor: MaterialStateProperty.all(Colors.transparent),
              ),
              child: Ink(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFFC107), Color(0xFFFF9800)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.orange.withOpacity(0.4),
                      offset: const Offset(0, 4),
                      blurRadius: 8,
                    ),
                  ],
                ),
                child: Container(
                  alignment: Alignment.center,
                  child: _buildLoginButtonChild('trader'),
                ),
              ),
            ),
          ),
          const SizedBox(height: 15),

          // روابط إنشاء الحساب
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              TextButton(
                onPressed: () => _showSignupDialog(context),
                child: Row(
                  children: [
                    const Icon(Icons.person_add,
                        size: 18, color: Color(0xFF5D4037)),
                    const SizedBox(width: 5),
                    Text(
                      'مستخدم جديد',
                      style: TextStyle(
                          color: const Color(0xFF5D4037),
                          fontSize: 14),
                    ),
                  ],
                ),
              ),
              Container(
                  width: 1, height: 20, color: Colors.grey[400]),
              TextButton(
                onPressed: () => _showTraderSignupDialog(context),
                child: Row(
                  children: [
                    const Icon(Icons.store,
                        size: 18, color: Color(0xFF5D4037)),
                    const SizedBox(width: 5),
                    Text(
                      'تاجر جديد',
                      style: TextStyle(
                          color: const Color(0xFF5D4037),
                          fontSize: 14),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),

          // نسيت كلمة المرور
          TextButton(
            onPressed: () => _showForgotPasswordDialog(context),
            child: const Text(
              'نسيت كلمة المرور؟',
              style: TextStyle(color: Color(0xFFFF9800), fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureItem({
    required IconData icon,
    required String text,
    Color iconColor = Colors.amber,
    Color textColor = Colors.black87,
  }) {
    return Row(
      children: [
        Icon(icon, color: iconColor, size: 28),
        const SizedBox(width: 16),
        Text(
          text,
          style: TextStyle(fontSize: 16, color: textColor),
        ),
      ],
    );
  }

  // ------------------- الواجهة الرئيسية -------------------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AnimatedGradientBackground(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWeb = constraints.maxWidth > 800;

            return SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: isWeb ? _buildWebLayout() : _buildMobileLayout(),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}