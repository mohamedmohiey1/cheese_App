import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import '../services/auth_service.dart';

class AdminDiscountsScreen extends StatefulWidget {
  const AdminDiscountsScreen({Key? key}) : super(key: key);

  @override
  State<AdminDiscountsScreen> createState() => _AdminDiscountsScreenState();
}

class _AdminDiscountsScreenState extends State<AdminDiscountsScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  bool _isLoading = false;

  Future<void> _updateDiscount(String productId, int percentage) async {
    try {
      await _firestore.collection('products').doc(productId).update({
        'discountPercentage': percentage,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تحديث الخصم بنجاح'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('خطأ: $e'), backgroundColor: Colors.red),
      );
    }
  }

  void _showDiscountDialog(String productId, String productName, int currentDiscount) {
    final controller = TextEditingController(text: currentDiscount.toString());
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('تحديد خصم لـ $productName'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'نسبة الخصم (%)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () {
              int? perc = int.tryParse(controller.text);
              if (perc != null && perc >= 0 && perc <= 100) {
                _updateDiscount(productId, perc);
                Navigator.pop(ctx);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('أدخل نسبة صحيحة بين 0 و100'), backgroundColor: Colors.red),
                );
              }
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthService>(context);
    if (!auth.isAdmin) {
      return const Scaffold(
        body: Center(child: Text('غير مصرح بالوصول')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('إدارة الخصومات'),
        backgroundColor: Colors.amber[700],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _firestore.collection('products').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('خطأ: ${snapshot.error}'));
          }
          final products = snapshot.data!.docs;
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: products.length,
            itemBuilder: (ctx, index) {
              final doc = products[index];
              final data = doc.data() as Map<String, dynamic>;
              final productId = doc.id;
              final name = data['name'] ?? 'بدون اسم';
              final price = (data['price'] as num?)?.toDouble() ?? 0.0;
              final discount = (data['discountPercentage'] as num?)?.toInt() ?? 0;
              final discountedPrice = price * (1 - discount / 100);
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(name),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('السعر الأصلي: ${price.toStringAsFixed(2)} ج.م'),
                      if (discount > 0) ...[
                        Text('بعد الخصم: ${discountedPrice.toStringAsFixed(2)} ج.م'),
                      ],
                    ],
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('$discount%', style: const TextStyle(fontWeight: FontWeight.bold)),
                      IconButton(
                        icon: const Icon(Icons.edit, color: Colors.amber),
                        onPressed: () => _showDiscountDialog(productId, name, discount),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}