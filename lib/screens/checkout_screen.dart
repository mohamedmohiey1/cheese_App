import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import '../providers/cart_provider.dart';
import '../services/auth_service.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _cityController = TextEditingController(text: 'دسوق');
  final _areaController = TextEditingController();
  final _buildingController = TextEditingController();
  final _floorController = TextEditingController();
  final _apartmentController = TextEditingController();
  final _placeNameController = TextEditingController();
  final _notesController = TextEditingController();

  String _paymentMethod = 'cash';
  bool _isLoading = false;
  List<Map<String, dynamic>> _savedAddresses = [];
  String? _selectedAddressId;

  Map<String, dynamic>? _discountData;
  bool _isDiscountLoading = true;
  double _discountAmount = 0.0;
  double _totalBeforeDiscount = 0.0;
  double _finalTotal = 0.0;
  double _shippingCost = 0.0;

  String _selectedGovernorate = 'الدقهلية';
  final List<String> _governorates = [
    'القاهرة', 'الجيزة', 'الإسكندرية', 'الدقهلية', 'البحيرة', 'دمياط', 'كفر الشيخ',
  ];

  @override
  void initState() {
    super.initState();
    _loadUserData();
    _loadUserAddresses();
    _loadUserDiscount();
  }

  Future<void> _loadUserData() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      if (userDoc.exists) {
        final data = userDoc.data()!;
        setState(() {
          _nameController.text = data['name']?.toString() ?? '';
          _phoneController.text = data['phone']?.toString() ?? '';
          _addressController.text = data['address']?.toString() ?? '';
          _cityController.text = data['city']?.toString() ?? 'دسوق';
          _areaController.text = data['area']?.toString() ?? '';
          _selectedGovernorate = data['governorate']?.toString() ?? _selectedGovernorate;
        });
      }
    } catch (e) {
      debugPrint('⚠️ خطأ في تحميل بيانات المستخدم: $e');
    }
  }

  Future<void> _loadUserAddresses() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('addresses')
          .orderBy('createdAt', descending: true)
          .get();
      setState(() {
        _savedAddresses = snapshot.docs.map((doc) {
          final data = doc.data();
          return {
            'id': doc.id,
            'title': data['title'] ?? 'العنوان الرئيسي',
            'address': data['address'] ?? '',
            'building': data['building'] ?? '',
            'floor': data['floor'] ?? '',
            'apartment': data['apartment'] ?? '',
            'placeName': data['placeName'] ?? '',
            'city': data['city'] ?? 'دسوق',
            'area': data['area'] ?? '',
            'governorate': data['governorate'] ?? _selectedGovernorate,
          };
        }).toList();
      });
    } catch (e) {
      debugPrint('⚠️ خطأ في تحميل العناوين: $e');
    }
  }

  Future<void> _loadUserDiscount() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        setState(() => _isDiscountLoading = false);
        return;
      }
      final discountDoc = await FirebaseFirestore.instance
          .collection('discounts')
          .doc(user.uid)
          .get();
      if (discountDoc.exists) {
        final data = discountDoc.data()!;
        setState(() {
          _discountData = {
            'code': data['discountCode'],
            'value': data['value'],
            'used': data['used'] ?? false,
          };
        });
        debugPrint('🎟️ تم تحميل الخصم: ${data['discountCode']} بقيمة ${data['value']}%');
      } else {
        debugPrint('ℹ️ لا يوجد خصم للمستخدم');
      }
    } catch (e) {
      debugPrint('⚠️ خطأ في تحميل الخصم: $e');
    } finally {
      setState(() => _isDiscountLoading = false);
    }
  }

  void _calculateTotals(CartProvider cart) {
    _totalBeforeDiscount = cart.totalAmount ?? 0.0;
    if (_totalBeforeDiscount > 2000) {
      _shippingCost = 0.0;
    } else {
      if (_selectedGovernorate == 'كفر الشيخ' || _selectedGovernorate == 'دمياط') {
        _shippingCost = 50.0;
      } else {
        _shippingCost = 80.0;
      }
    }
    if (_discountData != null && _discountData!['used'] == false) {
      final discountValue = _discountData!['value'] as int;
      _discountAmount = _totalBeforeDiscount * (discountValue / 100);
    } else {
      _discountAmount = 0.0;
    }
    _finalTotal = _totalBeforeDiscount - _discountAmount + _shippingCost;
  }

  @override
  Widget build(BuildContext context) {
    final cart = Provider.of<CartProvider>(context);
    _calculateTotals(cart);
    return Scaffold(
      appBar: AppBar(
        title: const Text('إتمام الطلب'),
        backgroundColor: const Color.fromARGB(255, 31, 30, 30),
        elevation: 0,
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth > 800) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 320,
                  color: Colors.grey[50],
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _orderSummary(cart),
                        const SizedBox(height: 20),
                        _discountSection(),
                        const SizedBox(height: 30),
                        _confirmButton(),
                        const SizedBox(height: 20),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.info, size: 18, color: Colors.grey),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'سيتم التواصل معك لتأكيد الطلب',
                                  style: TextStyle(fontSize: 12, color: Colors.grey),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _customerInfo(),
                          const SizedBox(height: 24),
                          _addressInfo(),
                          const SizedBox(height: 24),
                          _paymentSection(),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          } else {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _orderSummary(cart),
                    const SizedBox(height: 20),
                    _discountSection(),
                    const SizedBox(height: 20),
                    _customerInfo(),
                    const SizedBox(height: 20),
                    _addressInfo(),
                    const SizedBox(height: 20),
                    _paymentSection(),
                    const SizedBox(height: 30),
                    _confirmButton(),
                  ],
                ),
              ),
            );
          }
        },
      ),
    );
  }

  Widget _orderSummary(CartProvider cart) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('ملخص الطلب', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [const Text('عدد المنتجات'), Text('${cart.itemCount ?? 0} منتج')],
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('الإجمالي قبل الخصم'),
                Text('${_totalBeforeDiscount.toStringAsFixed(2)} ج.م', style: const TextStyle(fontSize: 16)),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('مصاريف الشحن'),
                Text(
                  _shippingCost == 0 ? 'مجاني 🎉' : '${_shippingCost.toStringAsFixed(2)} ج.م',
                  style: TextStyle(
                    color: _shippingCost == 0 ? Colors.green : Colors.black,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            if (_shippingCost == 0 && _totalBeforeDiscount > 2000)
              Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.green[50],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.local_shipping, color: Colors.green, size: 18),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '🎉 مبروك! حصلت على شحن مجاني للطلبات فوق 2000 جنيه',
                        style: TextStyle(
                          color: Colors.green,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else if (_totalBeforeDiscount < 2000)
              Builder(
                builder: (_) {
                  final remaining = 2000 - _totalBeforeDiscount;
                  return Container(
                    margin: const EdgeInsets.only(top: 8),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.orange[50],
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.info_outline, color: Color.fromARGB(255, 47, 46, 46), size: 18),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'أضف ${remaining.toStringAsFixed(0)} جنيه واحصل على شحن مجاني 🚀',
                            style: const TextStyle(
                              color: Color.fromARGB(255, 46, 46, 45),
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            if (_totalBeforeDiscount < 2000)
              Builder(
                builder: (_) {
                  final progress = (_totalBeforeDiscount / 2000).clamp(0.0, 1.0);
                  return Container(
                    margin: const EdgeInsets.only(top: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'التقدم نحو الشحن المجاني',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 8,
                            backgroundColor: Colors.grey[300],
                            valueColor: const AlwaysStoppedAnimation<Color>(Color.fromARGB(255, 31, 30, 29)),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${(progress * 100).toStringAsFixed(0)}% من 2000 جنيه',
                          style: const TextStyle(fontSize: 11, color: Color.fromARGB(255, 59, 59, 59)),
                        ),
                      ],
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _discountSection() {
    if (_isDiscountLoading) return const Center(child: CircularProgressIndicator());
    if (_discountData == null) return const SizedBox.shrink();
    final isUsed = _discountData!['used'] == true;
    final discountValue = _discountData!['value'] as int;
    final discountCode = _discountData!['code'] as String;
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      elevation: 3,
      color: isUsed ? const Color.fromARGB(255, 45, 44, 44) : const Color.fromARGB(255, 44, 43, 42),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.local_offer, color: Color.fromARGB(255, 37, 37, 36)),
                const SizedBox(width: 8),
                const Text('كود الخصم', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 10),
            if (isUsed)
              const Text('تم استخدام كود الخصم مسبقاً', style: TextStyle(color: Colors.grey))
            else ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    discountCode,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2,
                      color: Color.fromARGB(255, 30, 30, 30),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.green[100],
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'خصم $discountValue%',
                      style: TextStyle(color: Colors.green[800], fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('قيمة الخصم:'),
                    Text(
                      '- ${_discountAmount.toStringAsFixed(2)} ج.م',
                      style: const TextStyle(
                        color: Colors.green,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('الإجمالي النهائي:', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  Text(
                    '${_finalTotal.toStringAsFixed(2)} ج.م',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: const Color.fromARGB(255, 31, 30, 29),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _customerInfo() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('معلومات العميل', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          _field(_nameController, 'الاسم الكامل', Icons.person, required: true),
          const SizedBox(height: 10),
          _field(_phoneController, 'رقم الهاتف', Icons.phone, required: true, keyboard: TextInputType.phone),
        ],
      );

  Widget _addressInfo() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('عنوان التوصيل', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          if (_savedAddresses.isNotEmpty)
            ElevatedButton.icon(
              onPressed: _showAddressesDialog,
              icon: const Icon(Icons.location_on),
              label: const Text('استخدام عنوان محفوظ'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color.fromARGB(255, 28, 27, 27),
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 50),
              ),
            ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            value: _selectedGovernorate,
            items: _governorates.map((gov) => DropdownMenuItem(value: gov, child: Text(gov))).toList(),
            onChanged: (value) {
              setState(() {
                _selectedGovernorate = value!;
              });
            },
            decoration: InputDecoration(
              labelText: 'اختر المحافظة',
              prefixIcon: Icon(Icons.location_city, color: const Color.fromARGB(255, 37, 36, 35)),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
            validator: (value) => value == null ? 'هذا الحقل مطلوب' : null,
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.amber[50],
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.info_outline, size: 14, color: Color.fromARGB(255, 36, 35, 34)),
                SizedBox(width: 4),
                Text(
                  'الشحن: كفر الشيخ ودمياط 50 ج.م - باقي المحافظات 80 ج.م',
                  style: TextStyle(fontSize: 12, color: Color.fromARGB(255, 29, 29, 29)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _field(_areaController, 'المنطقة', Icons.map, required: true),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _field(_buildingController, 'المبنى', Icons.home)),
              const SizedBox(width: 10),
              Expanded(child: _field(_floorController, 'الطابق', Icons.stairs)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _field(_apartmentController, 'الشقة', Icons.door_front_door)),
              const SizedBox(width: 10),
              Expanded(child: _field(_placeNameController, 'اسم المكان', Icons.place)),
            ],
          ),
          const SizedBox(height: 10),
          _field(_addressController, 'العنوان التفصيلي', Icons.location_on, required: true, maxLines: 2),
          const SizedBox(height: 10),
          _field(_notesController, 'ملاحظات إضافية', Icons.note, maxLines: 3),
        ],
      );

  Widget _paymentSection() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('طريقة الدفع', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 5),
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            elevation: 2,
            child: RadioListTile<String>(
              title: const Text('💵 نقدي عند الاستلام'),
              value: 'cash',
              groupValue: _paymentMethod,
              onChanged: (v) => setState(() => _paymentMethod = v!),
            ),
          ),
        ],
      );

  Widget _confirmButton() => SizedBox(
        width: double.infinity,
        height: 50,
        child: ElevatedButton(
          onPressed: _isLoading ? null : _confirmOrder,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color.fromARGB(255, 46, 45, 45),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          child: _isLoading
              ? const CircularProgressIndicator(color: Colors.white)
              : const Text('تأكيد الطلب', style: TextStyle(fontSize: 18)),
        ),
      );

  TextFormField _field(
    TextEditingController controller,
    String label,
    IconData icon, {
    bool required = false,
    int maxLines = 1,
    TextInputType keyboard = TextInputType.text,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboard,
      maxLines: maxLines,
      validator: required ? (v) => v!.isEmpty ? 'حقل مطلوب' : null : null,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: const Color.fromARGB(255, 46, 46, 45)),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  void _showAddressesDialog() {
    showModalBottomSheet(
      context: context,
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('اختر عنوان محفوظ', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            Expanded(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _savedAddresses.length,
                itemBuilder: (context, index) {
                  final address = _savedAddresses[index];
                  return ListTile(
                    leading: const Icon(Icons.location_on, color: Color.fromARGB(255, 36, 36, 34)),
                    title: Text(address['title'] ?? 'عنوان ${index + 1}'),
                    subtitle: Text(address['address'] ?? ''),
                    onTap: () {
                      _useSavedAddress(address);
                      Navigator.pop(context);
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إغلاق'),
            ),
          ],
        ),
      ),
    );
  }

  void _useSavedAddress(Map<String, dynamic> address) {
    setState(() {
      _selectedAddressId = address['id'];
      _addressController.text = address['address'] ?? '';
      _selectedGovernorate = address['governorate'] ?? _selectedGovernorate;
      _cityController.text = address['city'] ?? 'الكوم الكبير';
      _areaController.text = address['area'] ?? '';
      _buildingController.text = address['building'] ?? '';
      _floorController.text = address['floor'] ?? '';
      _apartmentController.text = address['apartment'] ?? '';
      _placeNameController.text = address['placeName'] ?? '';
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('✓ تم تعبئة البيانات من العنوان المحفوظ'),
        backgroundColor: Colors.green,
        duration: Duration(seconds: 2),
      ),
    );
  }

  Future<void> _confirmOrder() async {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('⚠️ يرجى ملء جميع الحقول المطلوبة'), backgroundColor: Color.fromARGB(255, 37, 36, 36)),
      );
      return;
    }

    final cart = Provider.of<CartProvider>(context, listen: false);
    if (cart.itemsList.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('⚠️ السلة فارغة'), backgroundColor: Color.fromARGB(255, 35, 34, 33)),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception('يجب تسجيل الدخول');

      final fullAddress = _buildFullAddress();
      if (fullAddress.isEmpty) throw Exception('يرجى إدخال العنوان التفصيلي');

      String orderId = '';

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final discountRef = FirebaseFirestore.instance.collection('discounts').doc(user.uid);
        final discountSnapshot = await transaction.get(discountRef);

        bool shouldApplyDiscount = _discountData != null &&
            _discountData!['used'] == false &&
            discountSnapshot.exists &&
            discountSnapshot.data()?['used'] == false;

        final Map<String, dynamic> orderData = {
          'userid': user.uid,
          'status': 'جديد',
          'adminConfirmed': false,
          'userEmail': user.email ?? '',
          'userName': _nameController.text.trim(),
          'userPhone': _phoneController.text.trim(),
          'address': fullAddress,
          'governorate': _selectedGovernorate,
          'city': _cityController.text.trim(),
          'area': _areaController.text.trim(),
          'items': cart.itemsList.map((e) => {
            'id': e.id,
            'name': e.name,
            'price': e.price,
            'quantity': e.quantity,
            'imageUrl': e.imageUrl ?? '',
          }).toList(),
          'paymentMethod': _paymentMethod,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        };

        if (_buildingController.text.trim().isNotEmpty) {
          orderData['building'] = _buildingController.text.trim();
        }
        if (_floorController.text.trim().isNotEmpty) {
          orderData['floor'] = _floorController.text.trim();
        }
        if (_apartmentController.text.trim().isNotEmpty) {
          orderData['apartment'] = _apartmentController.text.trim();
        }
        if (_placeNameController.text.trim().isNotEmpty) {
          orderData['placeName'] = _placeNameController.text.trim();
        }
        if (_notesController.text.trim().isNotEmpty) {
          orderData['notes'] = _notesController.text.trim();
        }

        final orderRef = FirebaseFirestore.instance.collection('orders').doc();
        orderId = orderRef.id;
        orderData['orderId'] = orderId;

        if (shouldApplyDiscount) {
          orderData.addAll({
            'discountCode': _discountData!['code'],
            'discountValue': _discountData!['value'],
            'discountAmount': _discountAmount,
            'totalBeforeDiscount': _totalBeforeDiscount,
            'shippingCost': _shippingCost,
            'total': _finalTotal,
          });
          transaction.update(discountRef, {'used': true});
          _discountData?['used'] = true;
        } else {
          orderData['shippingCost'] = _shippingCost;
          orderData['total'] = _finalTotal;
        }

        transaction.set(orderRef, orderData);
      });

      debugPrint('✅ تم إنشاء الطلب: $orderId');

      // ========== إرسال إشعار داخلي للمشرف ==========
      try {
        await FirebaseFirestore.instance.collection('admin_notifications').add({
          'type': 'new_order',
          'title': 'طلب جديد',
          'message': 'طلب جديد من ${_nameController.text.trim()}',
          'orderId': orderId,
          'userName': _nameController.text.trim(),
          'userPhone': _phoneController.text.trim(),
          'totalAmount': _finalTotal,
          'read': false,
          'createdAt': FieldValue.serverTimestamp(),
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        });
        debugPrint('🔔 تم إرسال إشعار للمشرف');
      } catch (e) {
        debugPrint('⚠️ تعذر إرسال الإشعار للمشرف: $e');
      }

      await _saveUserData(user.uid);
      debugPrint('✅ تم حفظ بيانات المستخدم');
      await _updatePurchasedKilos(user.uid, cart);
      debugPrint('✅ تم تحديث purchasedKilos');
      cart.clearCart();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.white),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('تم تأكيد الطلب بنجاح', style: TextStyle(fontWeight: FontWeight.bold)),
                      if (_discountData != null && _discountData!['used'] == true)
                        const Text('تم استخدام كود الخصم', style: TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 4),
          ),
        );
        Navigator.popUntil(context, (route) => route.isFirst);
      }
    } catch (e) {
      debugPrint('❌ خطأ في إنشاء الطلب: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.error, color: Colors.white),
                const SizedBox(width: 10),
                Expanded(child: Text(_getErrorMessage(e))),
              ],
            ),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _buildFullAddress() {
    List<String> parts = [];
    if (_addressController.text.isNotEmpty) parts.add(_addressController.text);
    if (_buildingController.text.isNotEmpty) parts.add('مبنى ${_buildingController.text}');
    if (_floorController.text.isNotEmpty) parts.add('طابق ${_floorController.text}');
    if (_apartmentController.text.isNotEmpty) parts.add('شقة ${_apartmentController.text}');
    if (_placeNameController.text.isNotEmpty) parts.add('(${_placeNameController.text})');
    return parts.join('، ');
  }

  Future<void> _saveUserData(String userId) async {
    try {
      await FirebaseFirestore.instance.collection('users').doc(userId).update({
        'name': _nameController.text.trim(),
        'phone': _phoneController.text.trim(),
        'address': _addressController.text.trim(),
        'governorate': _selectedGovernorate,
        'city': _cityController.text.trim(),
        'area': _areaController.text.trim(),
        'lastUpdated': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('⚠️ خطأ في حفظ بيانات المستخدم: $e');
    }
  }

  Future<void> _updatePurchasedKilos(String userId, CartProvider cart) async {
    try {
      final userDoc = await FirebaseFirestore.instance.collection('users').doc(userId).get();
      final role = userDoc.data()?['role'] ?? 'user';
      if (role == 'trader') {
        final totalKilos = cart.itemsList.fold(0.0, (sum, item) => sum + item.quantity);
        await FirebaseFirestore.instance.collection('users').doc(userId).update({
          'purchasedKilos': FieldValue.increment(totalKilos),
        });
        debugPrint('📦 تم تحديث purchasedKilos للتاجر: +$totalKilos كجم');
      }
    } catch (e) {
      debugPrint('⚠️ خطأ في تحديث purchasedKilos: $e');
    }
  }

  String _getErrorMessage(dynamic error) {
    final str = error.toString();
    if (str.contains('permission-denied')) {
      return 'لا تملك صلاحية إنشاء طلب. تأكد من تسجيل الدخول.';
    }
    if (str.contains('network')) {
      return 'خطأ في الاتصال بالإنترنت. تحقق من اتصالك.';
    }
    return 'حدث خطأ: ${str.length > 100 ? '${str.substring(0, 100)}...' : str}';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _cityController.dispose();
    _areaController.dispose();
    _buildingController.dispose();
    _floorController.dispose();
    _apartmentController.dispose();
    _placeNameController.dispose();
    _notesController.dispose();
    super.dispose();
  }
}