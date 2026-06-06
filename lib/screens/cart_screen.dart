// lib/screens/cart_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../providers/cart_provider.dart';
import '../services/auth_service.dart';
import 'checkout_screen.dart';
import 'login_screen.dart';

class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authService = Provider.of<AuthService>(context);
    final isLoggedIn = authService.isLoggedIn;
    final user = authService.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text('سلة التسوق'),
        backgroundColor: Colors.amber[700],
        foregroundColor: Colors.white,
        actions: [
          Consumer<CartProvider>(
            builder: (context, cartProvider, _) {
              if (cartProvider.isEmpty) return const SizedBox.shrink();
              return IconButton(
                icon: const Icon(Icons.delete_sweep),
                onPressed: () => _showClearCartDialog(context, cartProvider),
              );
            },
          ),
        ],
      ),
      body: Consumer2<CartProvider, AuthService>(
        builder: (context, cartProvider, authService, _) {
          final items = cartProvider.itemsList;
          final isTrader = authService.isTrader;

          if (items.isEmpty) {
            return _buildEmptyCart(context);
          }

          // استخدام LayoutBuilder للتكيف مع حجم الشاشة
          return LayoutBuilder(
            builder: (context, constraints) {
              // إذا كان العرض أكبر من 800 (ويب أو تابلت أفقي)
              if (constraints.maxWidth > 800) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // الشريط الجانبي (يظهر فقط على الويب)
                    _buildSidebar(
                      context,
                      cartProvider.totalAmount,
                      cartProvider.itemCount,
                      isLoggedIn,
                      isTrader,
                      user?.displayName ?? user?.email?.split('@').first ?? 'مستخدم',
                    ),
                    // المحتوى الرئيسي (قائمة المنتجات)
                    Expanded(
                      child: _buildCartContent(items, cartProvider, isTrader),
                    ),
                  ],
                );
              } else {
                // موبايل: تظهر القائمة أسفلها قسم الدفع
                return Column(
                  children: [
                    Expanded(child: _buildCartContent(items, cartProvider, isTrader)),
                    _buildCheckoutSection(
                      context,
                      cartProvider.totalAmount,
                      cartProvider.itemCount,
                      isLoggedIn,
                      isTrader,
                    ),
                  ],
                );
              }
            },
          );
        },
      ),
    );
  }

  // ======================= الشريط الجانبي للويب =======================
  Widget _buildSidebar(
    BuildContext context,
    double totalAmount,
    double totalQuantity,
    bool isLoggedIn,
    bool isTrader,
    String userName,
  ) {
    return Container(
      width: 280,
      color: Colors.grey[50],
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
            userName,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 20),
          const Divider(thickness: 1, indent: 20, endIndent: 20),
          const SizedBox(height: 10),

          // ملخص الطلب في الشريط الجانبي
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('الكمية الإجمالية:', style: TextStyle(color: Colors.grey)),
                    Text(
                      _formatQuantity(totalQuantity, isTrader),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('الإجمالي:', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    Text(
                      '${totalAmount.toStringAsFixed(1)} ج.م',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFFF9800),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 30),

          // زر متابعة الشراء في الشريط الجانبي
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: isLoggedIn
                    ? () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const CheckoutScreen()),
                        )
                    : () => _showLoginRequired(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF9800),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  isLoggedIn ? 'متابعة الشراء' : 'تسجيل الدخول للمتابعة',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ),

          const SizedBox(height: 12),

          // زر تفريغ السلة في الشريط الجانبي
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: SizedBox(
              width: double.infinity,
              height: 45,
              child: OutlinedButton(
                onPressed: () => _showClearCartDialog(context, Provider.of<CartProvider>(context, listen: false)),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Colors.red),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'تفريغ السلة',
                  style: TextStyle(color: Colors.red, fontSize: 16),
                ),
              ),
            ),
          ),

          const Spacer(),
          // روابط سريعة (اختياري)
          ListTile(
            leading: const Icon(Icons.home),
            title: const Text('الرئيسية'),
            onTap: () => Navigator.pop(context),
          ),
          ListTile(
            leading: const Icon(Icons.shopping_bag),
            title: const Text('متابعة التسوق'),
            onTap: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }

  // ======================= محتوى السلة (القائمة) =======================
  Widget _buildCartContent(
    List<CartItem> items,
    CartProvider cartProvider,
    bool isTrader,
  ) {
    // يمكن استخدام GridView في الشاشات الكبيرة جداً، لكن ListView مناسب هنا
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          elevation: 2,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                // صورة المنتج
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: CachedNetworkImage(
                    imageUrl: item.imageUrl,
                    width: 80,
                    height: 80,
                    fit: BoxFit.cover,
                    placeholder: (_, __) => Container(
                      width: 80,
                      height: 80,
                      color: Colors.grey[200],
                      child: const Center(
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                    errorWidget: (_, __, ___) => Container(
                      width: 80,
                      height: 80,
                      color: Colors.grey[200],
                      child: const Icon(Icons.broken_image, color: Colors.grey),
                    ),
                  ),
                ),
                const SizedBox(width: 12),

                // تفاصيل المنتج
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${item.price.toStringAsFixed(1)} ج.م / كجم',
                        style: const TextStyle(
                          color: Color(0xFFFF9800),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 8),
                      // عرض الكمية مع وحدة كجم (بتنسيق مختلف حسب التاجر)
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.grey[100],
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              _formatQuantity(item.quantity, isTrader),
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '= ${(item.price * item.quantity).toStringAsFixed(1)} ج.م',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // أزرار التحكم بالكمية
                Column(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.add_circle, color: Color(0xFFFF9800)),
                      onPressed: () => cartProvider.increaseQuantity(item.id),
                      constraints: const BoxConstraints(maxWidth: 36, maxHeight: 36),
                      padding: EdgeInsets.zero,
                    ),
                    IconButton(
                      icon: const Icon(Icons.remove_circle, color: Colors.grey),
                      onPressed: () => cartProvider.decreaseQuantity(item.id),
                      constraints: const BoxConstraints(maxWidth: 36, maxHeight: 36),
                      padding: EdgeInsets.zero,
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () => cartProvider.removeItem(item.id),
                      constraints: const BoxConstraints(maxWidth: 36, maxHeight: 36),
                      padding: EdgeInsets.zero,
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

  // ==================== باقي الدوال المساعدة (بدون تغيير) ====================
  Widget _buildEmptyCart(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.shopping_cart_outlined, size: 100, color: Colors.grey[300]),
          const SizedBox(height: 16),
          Text(
            'سلتك فارغة',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.grey[600]),
          ),
          const SizedBox(height: 8),
          Text(
            'أضف منتجات إلى السلة وستظهر هنا',
            style: TextStyle(fontSize: 14, color: Colors.grey[500]),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.arrow_back),
            label: const Text('تسوق الآن'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF9800),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }

  String _formatQuantity(double quantity, bool isTrader) {
    if (isTrader) {
      return '${quantity.toStringAsFixed(1)} كجم';
    } else {
      return '${quantity.toInt()} كجم';
    }
  }

  // قسم الدفع (للموبايل فقط)
  Widget _buildCheckoutSection(
    BuildContext context,
    double totalAmount,
    double totalQuantity,
    bool isLoggedIn,
    bool isTrader,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, -4),
          ),
        ],
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('إجمالي الكميات:', style: TextStyle(color: Colors.grey)),
                Text(
                  _formatQuantity(totalQuantity, isTrader),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('الإجمالي الكلي:', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                Text(
                  '${totalAmount.toStringAsFixed(1)} ج.م',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFFF9800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: isLoggedIn
                    ? () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const CheckoutScreen()),
                        )
                    : () => _showLoginRequired(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF9800),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: Text(
                  isLoggedIn ? 'متابعة الشراء' : 'تسجيل الدخول للمتابعة',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 45,
              child: OutlinedButton(
                onPressed: () => _showClearCartDialog(context, Provider.of<CartProvider>(context, listen: false)),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Colors.red),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('تفريغ السلة', style: TextStyle(color: Colors.red, fontSize: 16)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showClearCartDialog(BuildContext context, CartProvider cartProvider) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تفريغ السلة'),
        content: const Text('هل أنت متأكد من حذف جميع المنتجات من السلة؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () {
              cartProvider.clearCart();
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('تفريغ'),
          ),
        ],
      ),
    );
  }

  void _showLoginRequired(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('يجب تسجيل الدخول أولاً'),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(
          label: 'دخول',
          textColor: Colors.white,
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => LoginScreen()),
          ),
        ),
      ),
    );
  }
}