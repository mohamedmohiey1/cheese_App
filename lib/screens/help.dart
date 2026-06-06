import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class HelpScreen extends StatelessWidget {
  final String whatsappNumber = "1012781011";
  final String emailAddress = "mohammedmohiey04@gmail.com";

  final List<Map<String, dynamic>> faqs = [
    {
      'question': 'كيفية الطلب؟',
      'answer':
          '1. تصفح المنتجات\n2. اضغط على المنتج لرؤية التفاصيل\n3. اضغط على أيقونة السلة لإضافة المنتج\n4. انتقل للسلة من أيقونة السلة في الأعلى\n5. اضغط على "تابع للدفع"\n6. املأ بيانات التوصيل\n7. اضغط "تأكيد الطلب"',
    },
    {
      'question': 'هل التوصيل مجاني؟',
      'answer': 'التوصيل مجاني للطلبات فوق 200 جنيه، وتكلفة التوصيل 20 جنيه للطلبات الأقل',
    },
    {
      'question': 'ما هي مدة التوصيل؟',
      'answer': 'مدة التوصيل من 2 إلى 5 أيام عمل حسب المنطقة',
    },
    {
      'question': 'كيف يمكنني تتبع طلبي؟',
      'answer':
          'يمكنك تتبع طلبك من خلال:\n1. الذهاب لصفحة "طلباتي"\n2. اختيار الطلب\n3. رؤية حالة الطلب الحالية',
    },
    {
      'question': 'هل يمكنني إلغاء الطلب؟',
      'answer': 'يمكن إلغاء الطلب خلال ساعة من تقديمه فقط',
    },
    {
      'question': 'ما هي طرق الدفع المتاحة؟',
      'answer': '1. الدفع عند الاستلام\n2. البطاقات الائتمانية (قريباً)',
    },
    {
      'question': 'كيف أتصل بخدمة العملاء؟',
      'answer': 'يمكنك التواصل معنا عبر واتساب أو البريد الإلكتروني باستخدام الأزرار أعلاه.',
    },
  ];

  void _openWhatsApp(BuildContext context) async {
    final url = Uri.parse("https://wa.me/20$whatsappNumber?text=${Uri.encodeFull('مرحباً، أريد الاستفسار عن')}");
    try {
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      } else {
        final webUrl = Uri.parse("https://web.whatsapp.com/send?phone=20$whatsappNumber&text=${Uri.encodeFull('مرحباً')}");
        if (await canLaunchUrl(webUrl)) {
          await launchUrl(webUrl);
        } else {
          _showErrorDialog(context, 'لا يمكن فتح واتساب. يرجى التأكد من تثبيت تطبيق واتساب على جهازك.');
        }
      }
    } catch (e) {
      debugPrint("Error opening WhatsApp: $e");
      _showErrorDialog(context, 'حدث خطأ أثناء فتح واتساب. يرجى المحاولة مرة أخرى.');
    }
  }

  void _openEmail(BuildContext context) async {
    final url = Uri.parse(
      "mailto:$emailAddress?subject=${Uri.encodeFull('استفسار عن التطبيق')}&body=${Uri.encodeFull('مرحباً،\n\nأود الاستفسار عن:')}",
    );
    try {
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      } else {
        _showErrorDialog(context, 'لا يمكن فتح البريد الإلكتروني. يرجى التأكد من وجود تطبيق بريد على جهازك.');
      }
    } catch (e) {
      debugPrint("Error opening email: $e");
      _showErrorDialog(context, 'حدث خطأ أثناء فتح البريد الإلكتروني. يرجى المحاولة مرة أخرى.');
    }
  }

  void _showErrorDialog(BuildContext context, String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تنبيه'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('حسناً'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('المساعدة'),
        backgroundColor: Colors.amber[700],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          // تحديد ما إذا كان العرض أكبر من 800 (ويب)
          final isWeb = constraints.maxWidth > 800;

          return SingleChildScrollView(
            child: Center(
              child: Container(
                // تحديد أقصى عرض للمحتوى (700 بكسل للويب، غير محدد للموبايل)
                width: isWeb ? 900 : double.infinity,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // قسم التواصل (بنفس العرض)
                    Card(
                      elevation: 3,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'مرحبًا بك في خدمة العملاء',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'يمكنك التواصل معنا مباشرة عبر واتساب أو البريد الإلكتروني.',
                              style: TextStyle(color: Colors.grey[700]),
                            ),
                            const SizedBox(height: 20),
                            // أزرار التواصل - في الويب نعرضهم جنباً إلى جنب
                            if (isWeb)
                              Row(
                                children: [
                                  Expanded(
                                    child: _buildWhatsAppButton(context),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: _buildEmailButton(context),
                                  ),
                                ],
                              )
                            else
                              Column(
                                children: [
                                  _buildWhatsAppButton(context),
                                  const SizedBox(height: 10),
                                  _buildEmailButton(context),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // عنوان الأسئلة الشائعة
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        'الأسئلة الشائعة',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // الأسئلة الشائعة - في الويب نعرضها في عمودين
                    if (isWeb)
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 16,
                          mainAxisSpacing: 16,
                          childAspectRatio: 1.6, // نسبة مناسبة للسؤال والجواب
                        ),
                        itemCount: faqs.length,
                        itemBuilder: (context, index) {
                          return _buildFaqCard(faqs[index]);
                        },
                      )
                    else
                      Column(
                        children: faqs.map((faq) => _buildFaqCard(faq)).toList(),
                      ),

                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // بناء زر واتساب
  Widget _buildWhatsAppButton(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: () => _openWhatsApp(context),
      icon: const Icon(Icons.chat),
      label: const Text('محادثة واتساب'),
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.green[600],
        foregroundColor: Colors.white,
        minimumSize: const Size(double.infinity, 50),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }

  // بناء زر البريد الإلكتروني
  Widget _buildEmailButton(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: () => _openEmail(context),
      icon: const Icon(Icons.email),
      label: const Text('إرسال بريد إلكتروني'),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(double.infinity, 50),
        side: const BorderSide(color: Colors.amber, width: 1.5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }

  // بناء بطاقة السؤال الواحد (يمكن أن تكون في عمود أو شبكة)
  Widget _buildFaqCard(Map<String, dynamic> faq) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
      ),
      child: ExpansionTile(
        title: Text(
          faq['question'],
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              faq['answer'],
              style: const TextStyle(height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}