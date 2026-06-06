import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import '../providers/cart_provider.dart';
import '../providers/favorites.dart';
import '../services/auth_service.dart';

class ProductDetails extends StatefulWidget {
  final String productId;
  const ProductDetails({super.key, required this.productId});

  @override
  State<ProductDetails> createState() => _ProductDetailsState();
}

class _ProductDetailsState extends State<ProductDetails> {
  Map<String, dynamic>? _productData;
  
  // ✅ للمستخدم العادي (كمية صحيحة)
  double _userQuantity = 1.0;
  
  // ✅ للتاجر (يدعم الكسور)
  final TextEditingController _traderQuantityController = TextEditingController(text: '1.0');

  List<Map<String, dynamic>> _articles = [];
  bool _isLoadingArticles = true;
  List<Map<String, dynamic>> _relatedProducts = [];
  bool _isLoadingRelated = true;

  static const String defaultImageUrl =
      'https://firebasestorage.googleapis.com/v0/b/YOUR_PROJECT_ID.appspot.com/o/defaults%2Fdefault_product.png?alt=media';

  @override
  void initState() {
    super.initState();
    _loadProductData();
    _loadArticles();
    _loadRelatedProducts();
  }

  Future<void> _loadProductData() async {
    final doc = await FirebaseFirestore.instance
        .collection('products')
        .doc(widget.productId)
        .get();
    if (mounted) setState(() => _productData = doc.data());
  }

  void _loadArticles() {
    _articles = [
      {
        'title': 'شيدر',
        'description': 'دليل مبسط للتعرف على هذا المنتج اللبني الكلاسيكي',
        'imageUrl':
            'https://images.unsplash.com/photo-1568901346375-23c9450c58cd?auto=format&fit=crop&w=400&q=80',
        'url': 'https://share.google/zufeVsEl1izEEDhZZ'
      },
      {
        'title': 'Mozzarella?',
        'description': 'تعرف على صحة الجبنة الموزاريلا',
        'imageUrl':
            'https://images.unsplash.com/photo-1589985270826-4b7bb135bc9d?auto=format&fit=crop&w=400&q=80',
        'url': 'https://share.google/NCrpcvQizjWpIYTi0'
      },
      {
        'title': 'الجبنة الرومي',
        'description': 'تعرف على فوائد الجبنة الرومي',
        'imageUrl':
            'https://images.unsplash.com/photo-1546833999-b9f581a1996d?auto=format&fit=crop&w=400&q=80',
        'url': 'https://share.google/KlwBCenVYaGF9lLGE'
      },
    ];
    if (mounted) setState(() => _isLoadingArticles = false);
  }

  Future<void> _loadRelatedProducts() async {
    final snapshot = await FirebaseFirestore.instance
        .collection('products')
        .where(FieldPath.documentId, isNotEqualTo: widget.productId)
        .limit(5)
        .get();

    final products = snapshot.docs.map((doc) {
      final data = doc.data();
      return {
        'id': doc.id,
        'name': data['name'] ?? '',
        'price': (data['price'] ?? 0).toDouble(),
        'discountPercentage': (data['discountPercentage'] as num?)?.toDouble() ?? 0,
        'imageUrl': data['imageUrl'] ?? defaultImageUrl,
      };
    }).toList();

    if (mounted) {
      setState(() {
        _relatedProducts = products;
        _isLoadingRelated = false;
      });
    }
  }

  Widget _buildQuantitySelector(bool isTrader) {
    if (isTrader) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextFormField(
            controller: _traderQuantityController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              hintText: 'أدخل الكمية بالكيلو',
              labelText: 'الكمية (كجم)',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              prefixIcon: const Icon(Icons.edit, size: 20),
              suffixText: 'كجم',
              suffixStyle: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFFF9800)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'يمكنك طلب أي كمية بالكيلو جرام',
            style: TextStyle(fontSize: 12, color: Colors.grey[600]),
          ),
        ],
      );
    } else {
      return Row(
        children: [
          IconButton(
            icon: const Icon(Icons.remove_circle_outline),
            onPressed: _userQuantity > 1.0
                ? () => setState(() => _userQuantity -= 1.0)
                : null,
          ),
          Container(
            width: 40,
            alignment: Alignment.center,
            child: Text(
              _userQuantity.toStringAsFixed(0),
              style: const TextStyle(fontSize: 18),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.add_circle_outline),
            onPressed: () => setState(() => _userQuantity += 1.0),
          ),
          const SizedBox(width: 4),
          const Text(
            'كجم',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: Color(0xFFFF9800)),
          ),
        ],
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_productData == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final auth = Provider.of<AuthService>(context);
    final cartProvider = Provider.of<CartProvider>(context);
    final favoritesProvider = Provider.of<FavoritesProvider>(context);

    final name = _productData!['name'] ?? 'جبنة';
    final price = (_productData!['price'] ?? 0).toDouble();
    final discountPercentage = (_productData!['discountPercentage'] as num?)?.toDouble() ?? 0;
    final hasDiscount = discountPercentage > 0;
    final discountedPrice = hasDiscount ? price * (1 - discountPercentage / 100) : price;
    final stock = (_productData!['stock'] ?? 0).toInt();
    final imageUrl = _productData!['imageUrl'] ?? defaultImageUrl;
    final isTrader = auth.isTrader;

    return Scaffold(
      appBar: AppBar(
        title: Text(name),
        backgroundColor: Colors.amber.shade50,
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWeb = constraints.maxWidth > 800;

          return SingleChildScrollView(
            child: isWeb
                ? _buildWebLayout(
                    name,
                    price,
                    discountedPrice,
                    hasDiscount,
                    discountPercentage,
                    stock,
                    imageUrl,
                    isTrader,
                    cartProvider,
                    favoritesProvider,
                  )
                : _buildMobileLayout(
                    name,
                    price,
                    discountedPrice,
                    hasDiscount,
                    discountPercentage,
                    stock,
                    imageUrl,
                    isTrader,
                    cartProvider,
                    favoritesProvider,
                  ),
          );
        },
      ),
    );
  }

  // ======================= تخطيط الموبايل =======================
  Widget _buildMobileLayout(
    String name,
    double originalPrice,
    double discountedPrice,
    bool hasDiscount,
    double discountPercentage,
    int stock,
    String imageUrl,
    bool isTrader,
    CartProvider cartProvider,
    FavoritesProvider favoritesProvider,
  ) {
    return Column(
      children: [
        Image.network(
          imageUrl,
          height: 250,
          width: double.infinity,
          fit: BoxFit.cover,
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              // عرض السعر مع الخصم
              Row(
                children: [
                  if (hasDiscount)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Text(
                        '${originalPrice.toStringAsFixed(2)} ج.م',
                        style: const TextStyle(
                          decoration: TextDecoration.lineThrough,
                          color: Colors.grey,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  Text(
                    '${discountedPrice.toStringAsFixed(2)} ج.م / كجم',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFFF9800),
                    ),
                  ),
                  if (hasDiscount)
                    Container(
                      margin: const EdgeInsets.only(left: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.green,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        '-$discountPercentage%',
                        style: const TextStyle(color: Colors.white, fontSize: 12),
                      ),
                    ),
                ],
              ),
              Text('المخزون: $stock كجم'),
              const SizedBox(height: 16),
              const Text('الكمية', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              _buildQuantitySelector(isTrader),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        double quantity;
                        if (isTrader) {
                          quantity = double.tryParse(_traderQuantityController.text.trim()) ?? 1.0;
                          if (quantity <= 0) quantity = 1.0;
                        } else {
                          quantity = _userQuantity;
                        }

                        cartProvider.addItemWithQuantity(
                          widget.productId,
                          name,
                          discountedPrice, // ✅ استخدام السعر المخفض
                          imageUrl,
                          quantity,
                        );

                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('تمت الإضافة إلى السلة'),
                            backgroundColor: Colors.green,
                            duration: Duration(seconds: 1),
                          ),
                        );
                      },
                      child: const Text('أضف إلى السلة'),
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      favoritesProvider.isFavorite(widget.productId)
                          ? Icons.favorite
                          : Icons.favorite_border,
                      color: favoritesProvider.isFavorite(widget.productId) ? Colors.red : null,
                    ),
                    onPressed: () {
                      favoritesProvider.toggleFavorite(
                        widget.productId,
                        name,
                        imageUrl,
                        originalPrice, // نمرر السعر الأصلي لكن المفضلة لا تهتم بالسعر عادة
                        '',
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
        const Divider(),
        _buildRelatedSection(cartProvider),
        const Divider(),
        _buildArticlesSection(),
      ],
    );
  }

  // ======================= تخطيط الويب =======================
  Widget _buildWebLayout(
    String name,
    double originalPrice,
    double discountedPrice,
    bool hasDiscount,
    double discountPercentage,
    int stock,
    String imageUrl,
    bool isTrader,
    CartProvider cartProvider,
    FavoritesProvider favoritesProvider,
  ) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // العمود الأيسر: صورة المنتج + المقالات
          Expanded(
            flex: 2,
            child: Column(
              children: [
                // صورة المنتج (بحجم أكبر)
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.network(
                    imageUrl,
                    height: 350,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(height: 24),
                _buildArticlesSection(),
              ],
            ),
          ),
          const SizedBox(width: 24),
          // العمود الأيمن: تفاصيل المنتج + الإضافة للسلة + المنتجات المرتبطة
          Expanded(
            flex: 1,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // بطاقة تفاصيل المنتج
                Card(
                  elevation: 4,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        // عرض السعر مع الخصم
                        Row(
                          children: [
                            const Icon(Icons.attach_money, color: Color(0xFFFF9800)),
                            const SizedBox(width: 4),
                            if (hasDiscount)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: Text(
                                  '${originalPrice.toStringAsFixed(2)} ج.م',
                                  style: const TextStyle(
                                    decoration: TextDecoration.lineThrough,
                                    color: Colors.grey,
                                    fontSize: 18,
                                  ),
                                ),
                              ),
                            Text(
                              '${discountedPrice.toStringAsFixed(2)} ج.م / كجم',
                              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFFFF9800)),
                            ),
                            if (hasDiscount)
                              Container(
                                margin: const EdgeInsets.only(left: 12),
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.green,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  '-$discountPercentage%',
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(Icons.inventory, color: Colors.blue),
                            const SizedBox(width: 4),
                            Text(
                              'المخزون: $stock كجم',
                              style: const TextStyle(fontSize: 16),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        const Text('الكمية', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 8),
                        _buildQuantitySelector(isTrader),
                        const SizedBox(height: 24),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton(
                                onPressed: () {
                                  double quantity;
                                  if (isTrader) {
                                    quantity = double.tryParse(_traderQuantityController.text.trim()) ?? 1.0;
                                    if (quantity <= 0) quantity = 1.0;
                                  } else {
                                    quantity = _userQuantity;
                                  }

                                  cartProvider.addItemWithQuantity(
                                    widget.productId,
                                    name,
                                    discountedPrice, // ✅ استخدام السعر المخفض
                                    imageUrl,
                                    quantity,
                                  );

                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('تمت الإضافة إلى السلة'),
                                      backgroundColor: Colors.green,
                                      duration: Duration(seconds: 1),
                                    ),
                                  );
                                },
                                style: ElevatedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 16),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                child: const Text('أضف إلى السلة', style: TextStyle(fontSize: 18)),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Container(
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.grey.shade300),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: IconButton(
                                icon: Icon(
                                  favoritesProvider.isFavorite(widget.productId)
                                      ? Icons.favorite
                                      : Icons.favorite_border,
                                  color: favoritesProvider.isFavorite(widget.productId)
                                      ? Colors.red
                                      : Colors.grey,
                                  size: 28,
                                ),
                                onPressed: () {
                                  favoritesProvider.toggleFavorite(
                                    widget.productId,
                                    name,
                                    imageUrl,
                                    originalPrice,
                                    '',
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                // المنتجات المرتبطة
                if (!_isLoadingRelated && _relatedProducts.isNotEmpty)
                  Card(
                    elevation: 2,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'منتجات قد تعجبك',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            height: 240,
                            child: ListView.builder(
                              scrollDirection: Axis.horizontal,
                              itemCount: _relatedProducts.length,
                              itemBuilder: (context, index) {
                                final product = _relatedProducts[index];
                                final prodOriginalPrice = product['price'];
                                final prodDiscount = (product['discountPercentage'] ?? 0).toDouble();
                                final prodHasDiscount = prodDiscount > 0;
                                final prodDiscountedPrice = prodHasDiscount ? prodOriginalPrice * (1 - prodDiscount / 100) : prodOriginalPrice;
                                return Container(
                                  width: 150,
                                  margin: const EdgeInsets.only(right: 12),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.grey.withOpacity(0.1),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      ClipRRect(
                                        borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                                        child: Image.network(
                                          product['imageUrl'],
                                          height: 90,
                                          width: double.infinity,
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.all(8),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              product['name'],
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                                            ),
                                            const SizedBox(height: 4),
                                            // عرض السعر في المنتج المرتبط
                                            if (prodHasDiscount)
                                              Text(
                                                '${prodOriginalPrice.toStringAsFixed(2)} ج.م',
                                                style: const TextStyle(
                                                  decoration: TextDecoration.lineThrough,
                                                  color: Colors.grey,
                                                  fontSize: 10,
                                                ),
                                              ),
                                            Text(
                                              '${prodDiscountedPrice.toStringAsFixed(2)} ج.م',
                                              style: const TextStyle(
                                                fontSize: 13,
                                                color: Color(0xFFFF9800),
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                            SizedBox(
                                              width: double.infinity,
                                              child: ElevatedButton(
                                                onPressed: () {
                                                  cartProvider.addItemWithQuantity(
                                                    product['id'],
                                                    product['name'],
                                                    prodDiscountedPrice,
                                                    product['imageUrl'],
                                                    1.0,
                                                  );
                                                  ScaffoldMessenger.of(context).showSnackBar(
                                                    const SnackBar(
                                                      content: Text('تمت الإضافة'),
                                                      duration: Duration(seconds: 1),
                                                    ),
                                                  );
                                                },
                                                style: ElevatedButton.styleFrom(
                                                  padding: const EdgeInsets.symmetric(vertical: 6),
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius: BorderRadius.circular(8),
                                                  ),
                                                ),
                                                child: const Text('أضف', style: TextStyle(fontSize: 11)),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ======================= قسم المنتجات المرتبطة (للموبايل) =======================
  Widget _buildRelatedSection(CartProvider cartProvider) {
    if (_isLoadingRelated) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (_relatedProducts.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'منتجات قد تعجبك',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 220,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: _relatedProducts.length,
              itemBuilder: (context, index) {
                final product = _relatedProducts[index];
                final prodOriginalPrice = product['price'];
                final prodDiscount = (product['discountPercentage'] ?? 0).toDouble();
                final prodHasDiscount = prodDiscount > 0;
                final prodDiscountedPrice = prodHasDiscount ? prodOriginalPrice * (1 - prodDiscount / 100) : prodOriginalPrice;
                return Container(
                  width: 150,
                  margin: const EdgeInsets.only(left: 8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.08),
                        blurRadius: 12,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      ClipRRect(
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                        child: Image.network(
                          product['imageUrl'],
                          height: 90,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          product['name'],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      // عرض السعر
                      if (prodHasDiscount)
                        Text(
                          '${prodOriginalPrice.toStringAsFixed(2)} ج.م',
                          style: const TextStyle(
                            decoration: TextDecoration.lineThrough,
                            color: Colors.grey,
                            fontSize: 9,
                          ),
                        ),
                      Text(
                        '${prodDiscountedPrice.toStringAsFixed(2)} ج.م',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFFFF9800)),
                      ),
                      const SizedBox(height: 4),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () {
                            cartProvider.addItemWithQuantity(
                              product['id'],
                              product['name'],
                              prodDiscountedPrice,
                              product['imageUrl'],
                              1.0,
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('تمت الإضافة'),
                                duration: Duration(seconds: 1),
                              ),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                          ),
                          child: const Text('أضف', style: TextStyle(fontSize: 11)),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ======================= قسم المقالات =======================
  Widget _buildArticlesSection() {
    if (_isLoadingArticles) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'مقالات عن الجبن',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
        ),
        ..._articles.map((article) => _ArticleCard(article: article)).toList(),
      ],
    );
  }

  @override
  void dispose() {
    _traderQuantityController.dispose();
    super.dispose();
  }
}

// ======================= بطاقة المقالة (متجاوبة) =======================
class _ArticleCard extends StatelessWidget {
  final Map<String, dynamic> article;
  const _ArticleCard({required this.article});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWeb = constraints.maxWidth > 600;

        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: InkWell(
            onTap: () async {
              final url = article['url'] as String;
              if (await canLaunchUrl(Uri.parse(url))) {
                await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
              }
            },
            child: isWeb
                ? Row(
                    children: [
                      ClipRRect(
                        borderRadius: const BorderRadius.horizontal(left: Radius.circular(12)),
                        child: Image.network(
                          article['imageUrl'],
                          width: 200,
                          height: 120,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                article['title'],
                                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                article['description'],
                                style: const TextStyle(fontSize: 14),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                        child: Image.network(
                          article['imageUrl'],
                          height: 160,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              article['title'],
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
                            ),
                            const SizedBox(height: 4),
                            Text(article['description']),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }
}