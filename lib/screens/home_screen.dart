// lib/screens/home_screen.dart
import 'package:flutter/material.dart';
import 'package:mo/screens/admin_orders_screen.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:url_launcher/url_launcher.dart';
import 'account_info.dart';
import 'addresses_screen.dart';
import 'help.dart';
import '../services/auth_service.dart';
import '../providers/cart_provider.dart';
import '../providers/favorites.dart';
import 'product_details.dart';
import 'cart_screen.dart';
import 'orders_screen.dart';
import 'login_screen.dart';
import 'category_products_screen.dart';
import 'favorites_screen.dart';
import 'admin_screen.dart';
import 'recipes_screen.dart';
import 'discount_detail_screen.dart';
import 'trader_page.dart';
import 'admin_discounts_screen.dart';

// ==================== تعريف الألوان ====================
class AppColors {
  static const Color primary = Color(0xFFC69C6D);      // لون الجبنة الأساسي
  static const Color dark = Color(0xFF5D4037);         // بني غامق
  static const Color cream = Color(0xFFFFFBF5);        // كريم فاتح
  static const Color accent = Color(0xFF2E7D32);       // أخضر غامق مميز
  static const Color surface = Color(0xFFFFFFFF);      // أبيض
  static const Color text = Color(0xFF2D2D2D);         // نص غامق
  static const Color textLight = Color(0xFF757575);    // نص فاتح
  static const Color border = Color(0xFFEEEEEE);       // لون الحدود
  static const Color shadow = Color(0x1A000000);       // ظل خفيف
}

// ==================== ويدجت الخلفية المتحركة (محسنة) ====================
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
                Color(0xFFFFFBF5),
                Color(0xFFFDF8F0),
                Color(0xFFF7F1E8),
              ],
            ),
          ),
          child: widget.child,
        );
      },
    );
  }
}

class HomeScreen extends StatefulWidget {
  final String? discountCode;
  final int? discountValue;

  const HomeScreen({
    super.key,
    this.discountCode,
    this.discountValue,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  int _hoveredIndex = -1;
  bool _dismissedDiscount = false;
  bool _dismissedWebsiteBanner = false;

  late final List<Widget> _pages;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    _pages = const [
      ProductsTab(),
      CategoriesTab(),
      RecipesScreen(),
      FavoritesTab(),
      ProfileTab(),
    ];
  }

  Future<void> _launchWebsite() async {
    final Uri url = Uri.parse('https://mocheese.com');
    if (await canLaunchUrl(url)) {
      await launchUrl(url);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لا يمكن فتح الرابط')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cartProvider = Provider.of<CartProvider>(context);
    final authService = Provider.of<AuthService>(context);
    final bool showDiscount = !_dismissedDiscount &&
        widget.discountCode != null &&
        widget.discountValue != null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWeb = constraints.maxWidth > 800;

        return Scaffold(
          key: _scaffoldKey,
          appBar: AppBar(
            backgroundColor: AppColors.cream,
            elevation: 0,
            surfaceTintColor: Colors.transparent,
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Container(
                height: 1,
                color: AppColors.border,
              ),
            ),
            leading: isWeb
                ? IconButton(
                    icon: const Icon(Icons.menu, color: AppColors.dark),
                    onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                  )
                : null,
            title: Row(
              children: [
                Container(
                  width: 35,
                  height: 35,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.primary, width: 2),
                    image: const DecorationImage(
                      image: AssetImage('assets/images/mo.jpeg'),
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                const Text(
                  'MO for cheese',
                  style: TextStyle(
                    color: AppColors.dark,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ],
            ),
            actions: [
              Consumer<FavoritesProvider>(
                builder: (context, favoritesProvider, _) {
                  final count = favoritesProvider.favoritesCount;
                  return Stack(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.favorite_border, color: AppColors.dark),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const FavoritesScreen()),
                        ),
                      ),
                      if (count > 0)
                        Positioned(
                          right: 8,
                          top: 8,
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: const BoxDecoration(
                              color: Colors.red,
                              shape: BoxShape.circle,
                            ),
                            constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                            child: Text(
                              '$count',
                              style: const TextStyle(color: Colors.white, fontSize: 10),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              Stack(
                children: [
                  IconButton(
                    icon: const Icon(Icons.shopping_cart, color: AppColors.dark),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const CartScreen()),
                    ),
                  ),
                  if (cartProvider.itemCount > 0)
                    Positioned(
                      right: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                        ),
                        constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                        child: Text(
                          '${cartProvider.itemCount}',
                          style: const TextStyle(color: Colors.white, fontSize: 10),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
              ),
              Consumer<AuthService>(
                builder: (context, authService, _) {
                  if (authService.isAdmin) {
                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: Icon(Icons.percent, color: AppColors.primary),
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const AdminDiscountsScreen()),
                          ),
                          tooltip: 'إدارة الخصومات',
                        ),
                        IconButton(
                          icon: Icon(Icons.admin_panel_settings, color: AppColors.primary),
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const AdminOrdersScreen()),
                          ),
                          tooltip: 'لوحة الإدارة',
                        ),
                      ],
                    );
                  }
                  return const SizedBox.shrink();
                },
              ),
            ],
            iconTheme: const IconThemeData(color: AppColors.dark),
          ),
          drawer: isWeb ? _buildWebDrawer() : null,
          body: AnimatedGradientBackground(
            child: SafeArea(
              bottom: false,
              child: isWeb
                  ? _buildWebLayout()
                  : Column(
                      children: [
                        if (showDiscount) _buildDiscountBanner(context),
                        _buildWebsiteBanner(),
                        Expanded(child: _pages[_selectedIndex]),
                      ],
                    ),
            ),
          ),
          bottomNavigationBar: isWeb
              ? null
              : BottomNavigationBar(
                  currentIndex: _selectedIndex,
                  onTap: (index) => setState(() => _selectedIndex = index),
                  type: BottomNavigationBarType.fixed,
                  backgroundColor: Colors.white,
                  selectedItemColor: AppColors.primary,
                  unselectedItemColor: AppColors.textLight,
                  elevation: 15,
                  showUnselectedLabels: false,
                  items: const [
                    BottomNavigationBarItem(icon: Icon(Icons.home), label: 'الرئيسية'),
                    BottomNavigationBarItem(icon: Icon(Icons.category), label: 'الأقسام'),
                    BottomNavigationBarItem(icon: Icon(Icons.restaurant_menu), label: 'ركن الجبنة'),
                    BottomNavigationBarItem(icon: Icon(Icons.favorite), label: 'المفضلة'),
                    BottomNavigationBarItem(icon: Icon(Icons.person), label: 'حسابي'),
                  ],
                ),
        );
      },
    );
  }

  Widget _buildWebDrawer() {
    return Drawer(
      width: 280,
      child: Container(
        color: Colors.white,
        child: Column(
          children: [
            DrawerHeader(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.primary, AppColors.dark],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundImage: const AssetImage('assets/images/mo.jpeg'),
                    backgroundColor: Colors.white,
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'MO for cheese',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  _buildModernDrawerItem(0, Icons.home_outlined, 'الرئيسية'),
                  _buildModernDrawerItem(1, Icons.category_outlined, 'الأقسام'),
                  _buildModernDrawerItem(2, Icons.restaurant_menu_outlined, 'ركن الجبنة'),
                  _buildModernDrawerItem(3, Icons.favorite_outline, 'المفضلة'),
                  _buildModernDrawerItem(4, Icons.person_outline, 'حسابي'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModernDrawerItem(int index, IconData icon, String label) {
    final isSelected = _selectedIndex == index;
    final isHovered = _hoveredIndex == index;

    return MouseRegion(
      onEnter: (_) => setState(() => _hoveredIndex = index),
      onExit: (_) => setState(() => _hoveredIndex = -1),
      child: InkWell(
        onTap: () {
          setState(() => _selectedIndex = index);
          Navigator.pop(context);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected || isHovered ? AppColors.primary.withOpacity(0.1) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(icon, color: isSelected || isHovered ? AppColors.primary : AppColors.textLight),
              const SizedBox(width: 15),
              Text(
                label,
                style: TextStyle(
                  color: isSelected || isHovered ? AppColors.primary : AppColors.text,
                  fontWeight: isSelected || isHovered ? FontWeight.bold : FontWeight.normal,
                  fontSize: 16,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWebLayout() {
    final displayIndex = _hoveredIndex != -1 ? _hoveredIndex : _selectedIndex;

    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          if (widget.discountCode != null && widget.discountValue != null && !_dismissedDiscount)
            _buildDiscountBanner(context),
          _buildWebsiteBanner(),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              transitionBuilder: (Widget child, Animation<double> animation) {
                return FadeTransition(opacity: animation, child: child);
              },
              child: Container(
                key: ValueKey<int>(displayIndex),
                child: _pages[displayIndex],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDiscountBanner(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => DiscountDetailScreen(
              discountCode: widget.discountCode!,
              discountValue: widget.discountValue!,
            ),
          ),
        );
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        margin: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppColors.primary, AppColors.dark],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withOpacity(0.3),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            const Icon(Icons.local_offer, color: Colors.white, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'خصم خاص لك!',
                    style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    'كود: ${widget.discountCode} - خصم ${widget.discountValue}%',
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close, color: Colors.white, size: 20),
              onPressed: () => setState(() => _dismissedDiscount = true),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWebsiteBanner() {
    if (_dismissedWebsiteBanner) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.dark],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text(
            '🌐 زور موقعنا الرسمي',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ElevatedButton(
                onPressed: _launchWebsite,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  elevation: 2,
                ),
                child: const Text('فتح الموقع', style: TextStyle(fontSize: 12)),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.close, color: Colors.white, size: 20),
                onPressed: () {
                  setState(() {
                    _dismissedWebsiteBanner = true;
                  });
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ==================== ProductsTab (محسن) ====================
class ProductsTab extends StatefulWidget {
  const ProductsTab({super.key});

  @override
  State<ProductsTab> createState() => _ProductsTabState();
}

class _ProductsTabState extends State<ProductsTab> {
  String _selectedCategory = 'الكل';
  List<String> _categories = ['الكل'];
  bool _isLoadingCategories = true;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('products')
          .where('isAvailable', isEqualTo: true)
          .get();

      final Set<String> uniqueCategories = {'الكل'};
      for (var doc in snapshot.docs) {
        final category = doc['category']?.toString() ?? 'غير مصنف';
        if (category.isNotEmpty) uniqueCategories.add(category);
      }

      setState(() {
        _categories = uniqueCategories.toList();
        _isLoadingCategories = false;
      });
    } catch (e) {
      debugPrint('خطأ في تحميل التصنيفات: $e');
      setState(() => _isLoadingCategories = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Container(
            height: 55,
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: _isLoadingCategories
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _categories.length,
                    itemBuilder: (context, index) {
                      final category = _categories[index];
                      final isSelected = _selectedCategory == category;
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: ChoiceChip(
                          label: Text(category, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                          selected: isSelected,
                          onSelected: (selected) => setState(() {
                            _selectedCategory = selected ? category : 'الكل';
                          }),
                          backgroundColor: Colors.white,
                          selectedColor: AppColors.primary,
                          labelStyle: TextStyle(
                            color: isSelected ? Colors.white : AppColors.text,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(30),
                            side: BorderSide(
                              color: isSelected ? Colors.transparent : AppColors.border,
                            ),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          elevation: isSelected ? 3 : 0,
                          pressElevation: 2,
                        ),
                      );
                    },
                  ),
          ),
          Expanded(child: _buildProductsList()),
        ],
      ),
    );
  }

  Widget _buildProductsList() {
    return StreamBuilder<QuerySnapshot>(
      stream: _selectedCategory == 'الكل'
          ? FirebaseFirestore.instance
              .collection('products')
              .where('isAvailable', isEqualTo: true)
              .snapshots()
          : FirebaseFirestore.instance
              .collection('products')
              .where('isAvailable', isEqualTo: true)
              .where('category', isEqualTo: _selectedCategory)
              .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, size: 60, color: Colors.red),
                const SizedBox(height: 10),
                Text('حدث خطأ في تحميل المنتجات', style: TextStyle(color: Colors.red)),
              ],
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.shopping_bag_outlined, size: 80, color: Colors.grey[300]),
                const SizedBox(height: 15),
                Text('لا توجد منتجات متاحة حالياً', style: TextStyle(fontSize: 14, color: Colors.grey[600])),
              ],
            ),
          );
        }

        final products = snapshot.data!.docs;

        return RefreshIndicator(
          onRefresh: _loadCategories,
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 80),
            itemCount: products.length,
            itemBuilder: (context, index) {
              final product = products[index];
              final data = product.data() as Map<String, dynamic>;

              final name = data['name']?.toString() ?? 'منتج بدون اسم';
              final category = data['category']?.toString() ?? 'غير مصنف';
              final price = (data['price'] as num?)?.toDouble() ?? 0.0;
              final imageUrl = data['imageUrl']?.toString() ?? 'https://via.placeholder.com/150';
              final isAvailable = data['isAvailable'] == true;

              final discountPercentage = (data['discountPercentage'] as num?)?.toDouble() ?? 0;
              final hasDiscount = discountPercentage > 0;
              final discountedPrice = hasDiscount ? price * (1 - discountPercentage / 100) : price;

              final auth = Provider.of<AuthService>(context, listen: false);
              final isTrader = auth.isTrader;

              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 500),
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Card(
                      elevation: 3,
                      shadowColor: AppColors.shadow,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                        side: BorderSide(color: AppColors.border.withOpacity(0.5)),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(24),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => ProductDetails(productId: product.id),
                            ),
                          );
                        },
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // صورة المنتج مع Overlay
                            Stack(
                              children: [
                                ClipRRect(
                                  borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                                  child: CachedNetworkImage(
                                    imageUrl: imageUrl,
                                    height: 200,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                    placeholder: (context, url) => Container(
                                      height: 200,
                                      color: Colors.grey[100],
                                      child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                                    ),
                                    errorWidget: (context, url, error) => Container(
                                      height: 200,
                                      color: Colors.grey[100],
                                      child: Icon(Icons.broken_image, color: Colors.grey[400]),
                                    ),
                                  ),
                                ),
                                // Overlay متدرج في الأسفل
                                Positioned(
                                  bottom: 0,
                                  left: 0,
                                  right: 0,
                                  child: Container(
                                    height: 60,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.bottomCenter,
                                        end: Alignment.topCenter,
                                        colors: [
                                          Colors.black.withOpacity(0.3),
                                          Colors.transparent,
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            // تفاصيل المنتج
                            Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      color: AppColors.text,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: AppColors.primary.withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      category,
                                      style: TextStyle(color: AppColors.primary, fontSize: 12),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          if (hasDiscount)
                                            Text(
                                              '${price.toStringAsFixed(2)} ج.م',
                                              style: const TextStyle(
                                                decoration: TextDecoration.lineThrough,
                                                color: AppColors.textLight,
                                                fontSize: 14,
                                              ),
                                            ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                            decoration: BoxDecoration(
                                              color: AppColors.primary.withOpacity(0.12),
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                            child: Text(
                                              '${discountedPrice.toStringAsFixed(2)} ج.م',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                color: AppColors.primary,
                                                fontSize: 18,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (isAvailable && !isTrader)
                                        Consumer<CartProvider>(
                                          builder: (context, cartProvider, _) {
                                            final isInCart = cartProvider.isInCart(product.id);
                                            return ElevatedButton(
                                              onPressed: isInCart
                                                  ? null
                                                  : () {
                                                      cartProvider.addItem(
                                                        product.id,
                                                        name,
                                                        discountedPrice,
                                                        imageUrl,
                                                      );
                                                    },
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: isInCart ? AppColors.accent : AppColors.primary,
                                                shape: const CircleBorder(),
                                                padding: const EdgeInsets.all(12),
                                                elevation: 2,
                                              ),
                                              child: Icon(
                                                isInCart ? Icons.check : Icons.add_shopping_cart,
                                                color: Colors.white,
                                                size: 20,
                                              ),
                                            );
                                          },
                                        ),
                                    ],
                                  ),
                                  if (isTrader)
                                    const Padding(
                                      padding: EdgeInsets.only(top: 8),
                                      child: Text(
                                        'اضغط لاختيار الكمية',
                                        style: TextStyle(fontSize: 12, color: AppColors.primary, fontWeight: FontWeight.w500),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

// ==================== CategoriesTab (محسن) ====================
class CategoriesTab extends StatelessWidget {
  const CategoriesTab({super.key});

  static const List<Map<String, dynamic>> categories = [
    {'name': 'جاموسي كامل الدسم', 'image': 'assets/images/جريش.jpeg', 'color': Colors.deepOrange, 'isActive': true},
    {'name': 'زبد بلدي', 'image': 'assets/images/زبد.jpeg', 'color': Colors.amber, 'isActive': true},
    {'name': 'جبنة رومي', 'image': 'assets/images/رومي.jpeg', 'color': Colors.brown, 'isActive': true},
    {'name': 'جبنة موزاريللا', 'image': 'assets/images/mozzarella.jpeg', 'color': Colors.yellow, 'isActive': false},
    {'name': 'جبنة شيدر', 'image': 'assets/images/cheddar.jpeg', 'color': Colors.orange, 'isActive': false},
    {'name': 'جبنة حلوم', 'image': 'assets/images/haloumi.jpeg', 'color': Colors.red, 'isActive': false},
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: categories.length,
        itemBuilder: (context, index) {
          final category = categories[index];
          final name = category['name'] as String;
          final image = category['image'] as String;
          final isActive = category['isActive'] as bool;

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Card(
                  elevation: 3,
                  shadowColor: AppColors.shadow,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                    side: BorderSide(color: AppColors.border.withOpacity(0.5)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: isActive
                        ? () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => CategoryProductsScreen(
                                  categoryName: name,
                                  isActive: isActive,
                                ),
                              ),
                            );
                          }
                        : null,
                    child: Stack(
                      children: [
                        Image.asset(
                          image,
                          height: 200,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                        Container(
                          height: 200,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Colors.transparent, Colors.black.withOpacity(0.6)],
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: 16,
                          left: 16,
                          right: 16,
                          child: Text(
                            name,
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              shadows: [Shadow(blurRadius: 4, color: Colors.black26)],
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                        if (!isActive)
                          const Positioned(
                            top: 8,
                            right: 8,
                            child: _SoonBadge(),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SoonBadge extends StatelessWidget {
  const _SoonBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.7),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white, width: 1),
      ),
      child: const Text(
        'قريباً',
        style: TextStyle(fontSize: 12, color: Colors.white, fontWeight: FontWeight.bold),
      ),
    );
  }
}

// ==================== FavoritesTab (محسن) ====================
class FavoritesTab extends StatefulWidget {
  const FavoritesTab({super.key});

  @override
  State<FavoritesTab> createState() => _FavoritesTabState();
}

class _FavoritesTabState extends State<FavoritesTab> {
  @override
  Widget build(BuildContext context) {
    final favProvider = context.watch<FavoritesProvider>();
    final cartProvider = context.watch<CartProvider>();
    final auth = context.watch<AuthService>();

    if (auth.currentUser == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.favorite_border, size: 90, color: AppColors.textLight),
            const SizedBox(height: 10),
            Text('يجب تسجيل الدخول لعرض المفضلة', style: TextStyle(fontSize: 16, color: AppColors.textLight)),
            const SizedBox(height: 10),
            ElevatedButton(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LoginScreen())),
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
              child: const Text('تسجيل الدخول'),
            ),
          ],
        ),
      );
    }

    final favorites = favProvider.favorites;

    if (favorites.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.favorite_border, size: 80, color: Colors.grey[300]),
            const SizedBox(height: 16),
            Text('لا توجد منتجات في المفضلة', style: TextStyle(fontSize: 16, color: AppColors.textLight)),
            const SizedBox(height: 8),
            Text('اضغط على ♥ لإضافة منتجات للمفضلة', style: TextStyle(fontSize: 12, color: AppColors.textLight)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
      itemCount: favorites.length,
      itemBuilder: (context, index) {
        final product = favorites[index];
        final isInCart = cartProvider.isInCart(product.id);

        return Card(
          elevation: 2,
          shadowColor: AppColors.shadow,
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: AppColors.border.withOpacity(0.5)),
          ),
          child: Container(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    width: 80,
                    height: 80,
                    color: Colors.grey[50],
                    child: CachedNetworkImage(
                      imageUrl: product.imageUrl,
                      fit: BoxFit.cover,
                      placeholder: (_, __) => const Center(
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                        ),
                      ),
                      errorWidget: (_, __, ___) => Icon(Icons.shopping_bag, size: 32, color: Colors.grey[300]),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        product.name,
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: AppColors.text),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          product.category,
                          style: TextStyle(fontSize: 11, color: AppColors.primary),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${product.price.toStringAsFixed(2)} ج.م',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: isInCart ? AppColors.accent.withOpacity(0.1) : AppColors.primary.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: IconButton(
                        padding: EdgeInsets.zero,
                        icon: Icon(
                          isInCart ? Icons.check : Icons.add_shopping_cart,
                          size: 18,
                          color: isInCart ? AppColors.accent : AppColors.primary,
                        ),
                        onPressed: () {
                          if (!isInCart) {
                            cartProvider.addItem(product.id, product.name, product.price, product.imageUrl);
                          }
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.red.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: IconButton(
                        padding: EdgeInsets.zero,
                        icon: const Icon(Icons.favorite, size: 18, color: Colors.red),
                        onPressed: () => favProvider.removeFavorite(product.id),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ==================== ProfileTab (محسن) ====================
class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthService>(context);
    final user = auth.currentUser;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 80),
        children: [
          if (user != null)
            Card(
              elevation: 2,
              shadowColor: AppColors.shadow,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: AppColors.border.withOpacity(0.5)),
              ),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.primary.withOpacity(0.12),
                  child: Icon(Icons.person, color: AppColors.primary),
                ),
                title: Text(
                  user.displayName ?? user.email?.split('@')[0] ?? 'مستخدم',
                  style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.text),
                ),
                subtitle: Text(user.email ?? '', style: TextStyle(color: AppColors.textLight)),
                trailing: auth.isAdmin
                    ? Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'مشرف',
                          style: TextStyle(fontSize: 12, color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                      )
                    : null,
              ),
            ),
          const SizedBox(height: 20),
          if (auth.isAdmin) ...[
            Text(
              'إدارة المتجر',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.primary),
            ),
            const SizedBox(height: 10),
            _ProfileCard(
              icon: Icons.percent,
              title: 'إدارة الخصومات',
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminDiscountsScreen())),
            ),
            _ProfileCard(
              icon: Icons.admin_panel_settings,
              title: 'لوحة المشرف',
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminOrdersScreen())),
            ),
            _ProfileCard(
              icon: Icons.inventory,
              title: 'إدارة المنتجات',
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminScreen())),
            ),
            const SizedBox(height: 20),
          ],
          _ProfileCard(
            icon: Icons.person,
            title: 'معلومات الحساب',
            onTap: () {
              if (user != null) {
                Navigator.push(context, MaterialPageRoute(builder: (_) => AccountInfoScreen()));
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('يجب تسجيل الدخول أولاً'), backgroundColor: Colors.red),
                );
              }
            },
          ),
          _ProfileCard(
            icon: Icons.location_on,
            title: 'العناوين',
            onTap: () {
              if (user != null) {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const AddressesScreen()));
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('يجب تسجيل الدخول أولاً'), backgroundColor: Colors.red),
                );
              }
            },
          ),
          _ProfileCard(
            icon: Icons.receipt,
            title: 'طلباتي',
            onTap: () {
              if (user != null) {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const OrdersScreen()));
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('يجب تسجيل الدخول أولاً'), backgroundColor: Colors.red),
                );
              }
            },
          ),
          _ProfileCard(
            icon: Icons.help,
            title: 'مساعدة',
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => HelpScreen())),
          ),
          _ProfileCard(
            icon: Icons.store,
            title: 'منطقة التجار',
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TraderPage())),
          ),
          if (user != null)
            Card(
              elevation: 2,
              shadowColor: AppColors.shadow,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: AppColors.border.withOpacity(0.5)),
              ),
              child: ListTile(
                leading: const Icon(Icons.logout, color: Colors.red),
                title: const Text('تسجيل الخروج', style: TextStyle(color: Colors.red)),
                trailing: const Icon(Icons.arrow_forward_ios, color: Colors.red, size: 16),
                onTap: () => _showLogoutDialog(context, auth),
              ),
            ),
        ],
      ),
    );
  }

  void _showLogoutDialog(BuildContext context, AuthService auth) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('تسجيل الخروج'),
        content: const Text('هل أنت متأكد من تسجيل الخروج؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء', style: TextStyle(color: AppColors.textLight)),
          ),
          ElevatedButton(
            onPressed: () async {
              await auth.logout();
              if (context.mounted) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('تم تسجيل الخروج بنجاح'), backgroundColor: Colors.green),
                );
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (_) => LoginScreen()),
                  (route) => false,
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
            ),
            child: const Text('تسجيل الخروج'),
          ),
        ],
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  const _ProfileCard({required this.icon, required this.title, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        elevation: 2,
        shadowColor: AppColors.shadow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: AppColors.border.withOpacity(0.5)),
        ),
        child: ListTile(
          leading: Icon(icon, color: AppColors.primary),
          title: Text(title, style: const TextStyle(color: AppColors.text)),
          trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: AppColors.textLight),
          onTap: onTap,
        ),
      ),
    );
  }
}