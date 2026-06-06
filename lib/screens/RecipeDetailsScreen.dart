import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import '../providers/cart_provider.dart';
import 'product_details.dart';

class RecipeDetailsScreen extends StatefulWidget {
  final String recipeId;
  const RecipeDetailsScreen({super.key, required this.recipeId});

  @override
  _RecipeDetailsScreenState createState() => _RecipeDetailsScreenState();
}

class _RecipeDetailsScreenState extends State<RecipeDetailsScreen> {
  Map<String, dynamic>? _recipeData;
  List<Map<String, dynamic>> _recipeProducts = [];
  bool _isLoadingProducts = true;

  @override
  void initState() {
    super.initState();
    _loadRecipe();
  }

  Future<void> _loadRecipe() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('recipes')
          .doc(widget.recipeId)
          .get();

      final data = doc.data();
      if (data == null) return;

      setState(() => _recipeData = data);

      if (data['ingredientIds'] != null) {
        _loadRecipeProducts(List<String>.from(data['ingredientIds']));
      } else {
        setState(() => _isLoadingProducts = false);
      }
    } catch (e) {
      print('❌ Error loading recipe: $e');
    }
  }

  Future<void> _loadRecipeProducts(List<String> ids) async {
    if (ids.isEmpty) {
      setState(() => _isLoadingProducts = false);
      return;
    }

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('products')
          .where('categoryId', whereIn: ids)
          .get();

      final products = snapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          'name': data['name'] ?? '',
          'price': (data['price'] ?? 0).toDouble(),
          'imageUrl': data['imageUrl'] ?? '',
          'categoryId': data['categoryId'] ?? '',
        };
      }).toList();

      setState(() {
        _recipeProducts = products;
        _isLoadingProducts = false;
      });
    } catch (e) {
      print('❌ Error loading products: $e');
      setState(() => _isLoadingProducts = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_recipeData == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final cartProvider = Provider.of<CartProvider>(context);
    final title = _recipeData!['title'] ?? '';
    final description = _recipeData!['description'] ?? '';
    final ingredientsText = _recipeData!['ingredientsText'] ?? '';
    final steps = _recipeData!['stepsText'] ?? '';
    final prepTime = _recipeData!['prepTime'] ?? 0;
    final difficulty = _recipeData!['difficulty'] ?? '';
    final imageUrl = _recipeData!['imageUrl'] ?? '';

    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: CustomScrollView(
        slivers: [
          // Modern Hero Header
          SliverAppBar(
            expandedHeight: 300,
            pinned: true,
            stretch: true,
            backgroundColor: Colors.amber.shade800,
            flexibleSpace: FlexibleSpaceBar(
              title: Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
                  shadows: [Shadow(color: Colors.black26, blurRadius: 8)],
                ),
              ),
              background: imageUrl.isNotEmpty
                  ? Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.network(
                          imageUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            color: Colors.amber.shade100,
                            child: const Icon(Icons.food_bank,
                                size: 80, color: Colors.white54),
                          ),
                        ),
                        Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                Colors.black.withOpacity(0.7),
                              ],
                            ),
                          ),
                        ),
                      ],
                    )
                  : Container(
                      color: Colors.amber.shade200,
                      child: const Icon(Icons.food_bank,
                          size: 80, color: Colors.white54),
                    ),
            ),
          ),

          // Content
          SliverPadding(
            padding: const EdgeInsets.all(20),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // Quick Info Row
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Row(
                    children: [
                      _buildInfoChip(Icons.timer, '$prepTime دقيقة'),
                      const SizedBox(width: 12),
                      _buildInfoChip(Icons.bar_chart, difficulty),
                    ],
                  ),
                ),

                // Description Card
                if (description.isNotEmpty)
                  _buildSectionCard(
                    icon: Icons.description,
                    title: 'الوصف',
                    child: Text(
                      description,
                      style: const TextStyle(fontSize: 16, height: 1.5),
                    ),
                  ),

                // Ingredients Card
                if (ingredientsText.isNotEmpty)
                  _buildSectionCard(
                    icon: Icons.shopping_bag,
                    title: 'المكونات',
                    child: Text(
                      ingredientsText,
                      style: const TextStyle(fontSize: 16, height: 1.5),
                    ),
                  ),

                // Steps Card
                if (steps.isNotEmpty)
                  _buildSectionCard(
                    icon: Icons.restaurant_menu,
                    title: 'طريقة التحضير',
                    child: Text(
                      steps,
                      style: const TextStyle(fontSize: 16, height: 1.5),
                    ),
                  ),

                const SizedBox(height: 24),

                // Products Section Header
                if (!_isLoadingProducts && _recipeProducts.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.amber.shade100,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(Icons.production_quantity_limits,
                              color: Colors.amber.shade800, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          'المنتجات المطلوبة',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey.shade900,
                          ),
                        ),
                      ],
                    ),
                  ),

                // Products Horizontal List (VERTICAL CARDS)
                if (_isLoadingProducts)
                  const Center(child: CircularProgressIndicator())
                else if (_recipeProducts.isEmpty)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        children: [
                          Icon(Icons.inventory_2,
                              size: 60, color: Colors.grey.shade400),
                          const SizedBox(height: 12),
                          Text(
                            'لا توجد منتجات متاحة',
                            style: TextStyle(
                                fontSize: 16, color: Colors.grey.shade600),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  Container(
                    height: 250, // ارتفاع مناسب للكارد العمودي
                    margin: const EdgeInsets.only(bottom: 20),
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: _recipeProducts.length,
                      itemBuilder: (context, index) {
                        final product = _recipeProducts[index];
                        return _buildVerticalProductCard(product, cartProvider);
                      },
                    ),
                  ),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  // Modern info chip
  Widget _buildInfoChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: Colors.amber.shade800),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  // Modern card for sections
  Widget _buildSectionCard(
      {required IconData icon, required String title, required Widget child}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 20,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: Colors.amber.shade800, size: 20),
              const SizedBox(width: 10),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  // ✅ VERTICAL PRODUCT CARD – Full image + button only
  Widget _buildVerticalProductCard(
    Map<String, dynamic> product, CartProvider cartProvider) {
  final hasImage = product['imageUrl'].isNotEmpty;

  return GestureDetector(
    onTap: () {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ProductDetails(productId: product['id']),
        ),
      );
    },
    child: Container(
      width: 170,
      margin: const EdgeInsets.only(left: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 📝 اسم المنتج فوق الصورة
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Text(
              product['name'],
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          // 🖼️ صورة المنتج
          Expanded(
            child: ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(0)),
              child: hasImage
                  ? Image.network(
                      product['imageUrl'],
                      fit: BoxFit.cover,
                      alignment: Alignment.center,
                      errorBuilder: (_, __, ___) => Container(
                        color: Colors.grey.shade200,
                        child: const Icon(Icons.broken_image, color: Colors.grey),
                      ),
                    )
                  : Container(
                      color: Colors.grey.shade200,
                      child: const Icon(Icons.image_not_supported,
                          color: Colors.grey),
                    ),
            ),
          ),
          // 🛒 زر الإضافة
          SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: () {
                cartProvider.addItemWithQuantity(
                  product['id'],
                  product['name'],
                  product['price'],
                  product['imageUrl'],
                  1,
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.amber.shade700,
                foregroundColor: Colors.white,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
                ),
                elevation: 0,
              ),
              child: const Text(
                'أضف إلى السلة',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

}
