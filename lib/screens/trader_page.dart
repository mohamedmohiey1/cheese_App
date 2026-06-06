import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';

class TraderPage extends StatefulWidget {
  const TraderPage({super.key});

  @override
  State<TraderPage> createState() => _TraderPageState();
}

class _TraderPageState extends State<TraderPage> {
  final User _user = FirebaseAuth.instance.currentUser!;

  bool _isTrader = false;
  bool _isRoleLoading = true;

  bool _isProductLoading = false;
  bool _isFeedbackLoading = false;

  final _productFormKey = GlobalKey<FormState>();
  final _feedbackFormKey = GlobalKey<FormState>();

  final _productNameController = TextEditingController();
  final _productDescriptionController = TextEditingController(); // وصف المنتج
  final _productQuantityController = TextEditingController();
  final _productPhoneController = TextEditingController();
  final _feedbackCommentController = TextEditingController();

  double _rating = 3.0;

  @override
  void initState() {
    super.initState();
    _checkUserRole();
  }

  Future<void> _checkUserRole() async {
    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(_user.uid)
        .get();

    final role = doc.data()?['role'] ?? '';

    setState(() {
      _isTrader = role == 'trader';
      _isRoleLoading = false;
    });
  }

  @override
  void dispose() {
    _productNameController.dispose();
    _productDescriptionController.dispose();
    _productQuantityController.dispose();
    _productPhoneController.dispose();
    _feedbackCommentController.dispose();
    super.dispose();
  }

  void _showSnackbar(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.red : Colors.green,
      ),
    );
  }

  Future<void> _submitProductRequest() async {
    if (!_productFormKey.currentState!.validate()) return;

    setState(() => _isProductLoading = true);

    try {
      await FirebaseFirestore.instance.collection('product_requests').add({
        'userId': _user.uid,
        'userEmail': _user.email,
        'productName': _productNameController.text.trim(),
        'productDescription': _productDescriptionController.text.trim(),
        'expectedQuantity': _productQuantityController.text.trim(),
        'phone': _productPhoneController.text.trim(),
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });

      _productFormKey.currentState!.reset();
      _productDescriptionController.clear();
      _showSnackbar('تم إرسال الطلب بنجاح، في انتظار رد الأدمن');
    } catch (e) {
      print('Error submitting product request: $e');
      _showSnackbar('حدث خطأ', isError: true);
    }

    setState(() => _isProductLoading = false);
  }

  Future<void> _submitFeedback() async {
    setState(() => _isFeedbackLoading = true);

    try {
      await FirebaseFirestore.instance.collection('trader_feedback').add({
        'userId': _user.uid,
        'userEmail': _user.email,
        'rating': _rating,
        'comment': _feedbackCommentController.text.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      });

      _feedbackFormKey.currentState!.reset();
      setState(() => _rating = 3.0);

      _showSnackbar('شكراً لتقييمك');
    } catch (e) {
      print('Error submitting feedback: $e');
      _showSnackbar('حدث خطأ', isError: true);
    }

    setState(() => _isFeedbackLoading = false);
  }

  Future<void> _openWhatsApp() async {
    const phone = '201012781011';
    final url = Uri.parse('https://wa.me/$phone');
    await launchUrl(url, mode: LaunchMode.externalApplication);
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'approved':
        return Colors.green;
      case 'rejected':
        return Colors.red;
      default:
        return Colors.orange;
    }
  }

  String _getStatusText(String status) {
    switch (status) {
      case 'approved':
        return '✅ مقبول';
      case 'rejected':
        return '❌ مرفوض';
      default:
        return '⏳ قيد الانتظار';
    }
  }

  String _formatDate(Timestamp timestamp) {
    final date = timestamp.toDate();
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    if (_isRoleLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (!_isTrader) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Navigator.pop(context);
      });
      return const SizedBox.shrink();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWeb = constraints.maxWidth > 800;

        return Scaffold(
          appBar: AppBar(
            title: const Text('منطقة التجار'),
            centerTitle: true,
          ),
          body: isWeb
              ? _buildWebLayout()
              : _buildMobileLayout(),
        );
      },
    );
  }

  // ======================= تخطيط الموبايل (كما كان تقريباً) =======================
  Widget _buildMobileLayout() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _buildIntroCard(),
          const SizedBox(height: 20),
          _buildWhatsAppCard(),
          const SizedBox(height: 20),
          _buildProductRequestForm(),
          const SizedBox(height: 20),
          _buildPreviousRequests(),
          const SizedBox(height: 20),
          _buildFeedbackForm(),
        ],
      ),
    );
  }

  // ======================= تخطيط الويب =======================
  Widget _buildWebLayout() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // الشريط الجانبي
        _buildSidebar(),
        // المحتوى الرئيسي
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // صف من البطاقات العلوية (مقدمة + واتساب)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _buildIntroCard()),
                    const SizedBox(width: 16),
                    Expanded(child: _buildWhatsAppCard()),
                  ],
                ),
                const SizedBox(height: 24),
                // باقي المحتوى في شبكة من عمودين
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 2,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  childAspectRatio: 1.2,
                  children: [
                    _buildProductRequestForm(),
                    _buildFeedbackForm(),
                  ],
                ),
                const SizedBox(height: 24),
                // الطلبات السابقة (تمتد على عمودين)
                _buildPreviousRequests(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ======================= الشريط الجانبي =======================
  Widget _buildSidebar() {
    return Container(
      width: 280,
      color: Colors.grey[50],
      child: Column(
        children: [
          const SizedBox(height: 30),
          CircleAvatar(
            radius: 50,
            backgroundColor: Colors.amber[100],
            child: Icon(Icons.store, size: 50, color: Colors.amber[700]),
          ),
          const SizedBox(height: 10),
          Text(
            _user.displayName ?? _user.email?.split('@').first ?? 'تاجر',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 5),
          Text(
            _user.email ?? '',
            style: TextStyle(fontSize: 14, color: Colors.grey[600]),
          ),
          const SizedBox(height: 30),
          const Divider(thickness: 1, indent: 20, endIndent: 20),
          const SizedBox(height: 20),
          _buildSidebarItem(
            icon: Icons.info,
            text: 'مرحباً بك في منطقة التجار',
          ),
          _buildSidebarItem(
            icon: Icons.inventory,
            text: 'يمكنك طلب منتجات مخصصة',
          ),
          _buildSidebarItem(
            icon: Icons.star,
            text: 'قيم خدمتنا لمساعدتنا على التحسين',
          ),
          const Spacer(),
          ListTile(
            leading: const Icon(Icons.arrow_back),
            title: const Text('العودة للرئيسية'),
            onTap: () => Navigator.pop(context),
          ),
          ListTile(
            leading: const Icon(Icons.support_agent),
            title: const Text('الدعم الفني'),
            onTap: _openWhatsApp,
          ),
        ],
      ),
    );
  }

  Widget _buildSidebarItem({required IconData icon, required String text}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Colors.amber[700]),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: const TextStyle(fontSize: 14)),
          ),
        ],
      ),
    );
  }

  // ======================= الأقسام المشتركة =======================
  Widget _buildIntroCard() {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: const Padding(
        padding: EdgeInsets.all(16),
        child: Text(
          'منتجات طبيعية 100% بجودة عالية واستمرارية مضمونة.',
          style: TextStyle(fontSize: 16),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  Widget _buildWhatsAppCard() {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const Icon(Icons.chat, size: 40, color: Colors.green),
            const SizedBox(height: 10),
            const Text(
              'تواصل معنا مباشرة',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _openWhatsApp,
                icon: const Icon(Icons.chat),
                label: const Text('واتساب'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductRequestForm() {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _productFormKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'طلب منتج',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _productNameController,
                decoration: const InputDecoration(
                  labelText: 'اسم المنتج',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.shopping_bag),
                ),
                validator: (v) => v!.isEmpty ? 'أدخل اسم المنتج' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _productQuantityController,
                decoration: const InputDecoration(
                  labelText: 'الكمية',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.scale),
                ),
                validator: (v) => v!.isEmpty ? 'أدخل الكمية' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _productPhoneController,
                decoration: const InputDecoration(
                  labelText: 'رقم الموبايل',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.phone),
                ),
                validator: (v) => v!.isEmpty ? 'أدخل رقم الموبايل' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _productDescriptionController,
                decoration: const InputDecoration(
                  labelText: 'وصف المنتج (اختياري)',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.description),
                ),
                maxLines: 3,
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isProductLoading ? null : _submitProductRequest,
                  child: _isProductLoading
                      ? const CircularProgressIndicator()
                      : const Text('إرسال الطلب'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeedbackForm() {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _feedbackFormKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'تقييم الخدمة',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (index) {
                  return IconButton(
                    icon: Icon(
                      index < _rating.round()
                          ? Icons.star
                          : Icons.star_border,
                      color: Colors.amber,
                      size: 32,
                    ),
                    onPressed: () => setState(() => _rating = index + 1.0),
                  );
                }),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _feedbackCommentController,
                decoration: const InputDecoration(
                  labelText: 'تعليقك',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.comment),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isFeedbackLoading ? null : _submitFeedback,
                  child: _isFeedbackLoading
                      ? const CircularProgressIndicator()
                      : const Text('إرسال التقييم'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPreviousRequests() {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'طلباتي السابقة',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('product_requests')
                  .where('userId', isEqualTo: _user.uid)
                  .orderBy('createdAt', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Text('خطأ: ${snapshot.error}'),
                  );
                }
                final requests = snapshot.data?.docs ?? [];
                if (requests.isEmpty) {
                  return const Center(
                    child: Text('لا توجد طلبات سابقة'),
                  );
                }

                // استخدام GridView للويب (عندما يكون العرض > 800)
                // نتحقق من السياق الحالي
                final isWeb = MediaQuery.of(context).size.width > 800;

                return isWeb
                    ? GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: 1.8,
                        ),
                        itemCount: requests.length,
                        itemBuilder: (context, index) {
                          final doc = requests[index];
                          final data = doc.data() as Map<String, dynamic>;
                          return _buildRequestCard(data);
                        },
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: requests.length,
                        itemBuilder: (context, index) {
                          final doc = requests[index];
                          final data = doc.data() as Map<String, dynamic>;
                          return _buildRequestCard(data);
                        },
                      );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRequestCard(Map<String, dynamic> data) {
    final String productName = data['productName'] ?? 'غير معروف';
    final String quantity = data['expectedQuantity'] ?? 'غير محدد';
    final String phone = data['phone'] ?? 'غير متوفر';
    final String status = data['status'] ?? 'pending';
    final Timestamp? createdAt = data['createdAt'];

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text(productName),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('الكمية: $quantity'),
            Text('رقم الموبايل: $phone'),
            if (createdAt != null)
              Text(
                'التاريخ: ${_formatDate(createdAt)}',
                style: const TextStyle(fontSize: 11),
              ),
          ],
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: _getStatusColor(status).withOpacity(0.2),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            _getStatusText(status),
            style: TextStyle(
              color: _getStatusColor(status),
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ),
      ),
    );
  }
}