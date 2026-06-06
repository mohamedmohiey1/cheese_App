import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/favorites.dart';
import '../providers/cart_provider.dart';
import '../services/auth_service.dart';
import 'product_details.dart';

class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final favorites = context.watch<FavoritesProvider>().favorites;
    final auth = context.watch<AuthService>();
    final user = auth.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text('المفضلة'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: favorites.isEmpty
          ? const _EmptyFavorites()
          : LayoutBuilder(
              builder: (context, constraints) {
                // عدد الأعمدة حسب العرض
                int crossAxisCount = 2; // موبايل
                double childAspectRatio = 0.7; // نسبة البطاقة

                if (constraints.maxWidth > 1200) {
                  crossAxisCount = 5;
                  childAspectRatio = 0.75;
                } else if (constraints.maxWidth > 900) {
                  crossAxisCount = 4;
                  childAspectRatio = 0.75;
                } else if (constraints.maxWidth > 600) {
                  crossAxisCount = 3;
                  childAspectRatio = 0.72;
                }

                // لو العرض أكبر من 800 نضيف شريط جانبي
                if (constraints.maxWidth > 800) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // الشريط الجانبي للويب
                      _buildSidebar(
                        context,
                        favorites.length,
                        user?.displayName ?? user?.email?.split('@').first ?? 'زائر',
                      ),
                      // شبكة المنتجات
                      Expanded(
                        child: _FavoritesGrid(
                          favorites: favorites,
                          crossAxisCount: crossAxisCount,
                          childAspectRatio: childAspectRatio,
                        ),
                      ),
                    ],
                  );
                } else {
                  // موبايل: شبكة فقط
                  return _FavoritesGrid(
                    favorites: favorites,
                    crossAxisCount: crossAxisCount,
                    childAspectRatio: childAspectRatio,
                  );
                }
              },
            ),
    );
  }

  // الشريط الجانبي للويب
  Widget _buildSidebar(BuildContext context, int itemCount, String userName) {
    return Container(
      width: 260,
      color: Colors.grey[50],
      child: Column(
        children: [
          const SizedBox(height: 30),
          CircleAvatar(
            radius: 40,
            backgroundColor: Colors.amber[100],
            child: Icon(Icons.favorite, size: 40, color: Colors.amber[700]),
          ),
          const SizedBox(height: 10),
          Text(
            userName,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Text(
            'لديك $itemCount منتج في المفضلة',
            style: TextStyle(fontSize: 14, color: Colors.grey[600]),
          ),
          const SizedBox(height: 30),
          const Divider(thickness: 1, indent: 20, endIndent: 20),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('عدد المنتجات:', style: TextStyle(color: Colors.grey)),
                    Text('$itemCount', style: const TextStyle(fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('آخر تحديث:', style: TextStyle(color: Colors.grey)),
                    Text(
                      '${DateTime.now().hour}:${DateTime.now().minute.toString().padLeft(2, '0')}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Spacer(),
          ListTile(
            leading: const Icon(Icons.arrow_back),
            title: const Text('العودة للرئيسية'),
            onTap: () => Navigator.pop(context),
          ),
          ListTile(
            leading: const Icon(Icons.shopping_cart),
            title: const Text('عرض السلة'),
            onTap: () => Navigator.pushNamed(context, '/cart'),
          ),
        ],
      ),
    );
  }
}

/* ================= EMPTY STATE (كما هي) ================= */
class _EmptyFavorites extends StatelessWidget {
  const _EmptyFavorites();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: const [
          Icon(Icons.favorite_border, size: 80, color: Colors.grey),
          SizedBox(height: 16),
          Text(
            'لا توجد منتجات في المفضلة',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

/* ================= GRID (للعرض الشبكي) ================= */
class _FavoritesGrid extends StatelessWidget {
  final List<FavoriteItem> favorites;
  final int crossAxisCount;
  final double childAspectRatio;

  const _FavoritesGrid({
    required this.favorites,
    required this.crossAxisCount,
    required this.childAspectRatio,
  });

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: childAspectRatio,
      ),
      itemCount: favorites.length,
      itemBuilder: (context, index) {
        return FavoriteCard(product: favorites[index]);
      },
    );
  }
}

/* ================= CARD (مع تعديل طفيف) ================= */
class FavoriteCard extends StatelessWidget {
  final FavoriteItem product;

  const FavoriteCard({super.key, required this.product});

  @override
  Widget build(BuildContext context) {
    final cart = context.read<CartProvider>();
    final favorites = context.read<FavoritesProvider>();
    final isInCart = cart.isInCart(product.id);

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ProductDetails(productId: product.id),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // صورة المنتج (نسبة ثابتة)
              Expanded(
                flex: 3,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(
                    product.imageUrl,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      color: Colors.grey[200],
                      child: const Icon(Icons.image_not_supported),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              // معلومات المنتج
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.orange.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        product.category,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${product.price} ج.م',
                          style: const TextStyle(
                            color: Colors.orange,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        // زر الإضافة إلى السلة بشكل أصغر
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: Colors.orange.withOpacity(0.15),
                          child: IconButton(
                            icon: Icon(
                              isInCart ? Icons.check : Icons.add_shopping_cart,
                              size: 16,
                              color: Colors.orange,
                            ),
                            onPressed: () {
                              cart.addItem(
                                product.id,
                                product.name,
                                product.price,
                                product.imageUrl,
                              );
                              // إظهار رسالة صغيرة
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isInCart
                                        ? 'تم تحديث الكمية في السلة'
                                        : 'تمت الإضافة إلى السلة',
                                  ),
                                  duration: const Duration(seconds: 1),
                                  backgroundColor: Colors.green,
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              // زر إزالة من المفضلة (في الزاوية)
              Align(
                alignment: Alignment.topLeft,
                child: IconButton(
                  icon: const Icon(Icons.favorite, color: Colors.red, size: 20),
                  onPressed: () {
                    favorites.removeFavorite(product.id);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('تمت الإزالة من المفضلة'),
                        duration: Duration(seconds: 1),
                      ),
                    );
                  },
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}