// lib/services/order_status_helper.dart
import 'package:flutter/material.dart';

class OrderHelper{
  static Color getStatusColor(String status) {
    switch (status) {
      case 'جديد':
        return Colors.blue;
      case 'قيد التجهيز':
        return Colors.orange;
      case 'في الطريق':
        return Colors.purple;
      case 'تم التسليم':
      case 'مكتمل':
        return Colors.green;
      case 'ملغي':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  static String getStatusIcon(String status) {
    switch (status) {
      case 'جديد':
        return '🆕';
      case 'قيد التجهيز':
        return '⏳';
      case 'في الطريق':
        return '🚚';
      case 'تم التسليم':
        return '✅';
      case 'مكتمل':
        return '🎉';
      case 'ملغي':
        return '❌';
      default:
        return '📦';
    }
  }

  static bool isUserCancellable(String status) {
    return ['جديد', 'قيد التجهيز'].contains(status);
  }

  static bool isAdminCancellable(String status) {
    return !['مكتمل', 'ملغي'].contains(status);
  }

  static List<String> getAllStatuses() {
    return ['جديد', 'قيد التجهيز', 'في الطريق', 'تم التسليم', 'مكتمل', 'ملغي'];
  }

  static String getStatusMessage(String status) {
    switch (status) {
      case 'جديد':
        return 'تم استلام طلبك بنجاح';
      case 'قيد التجهيز':
        return 'جاري تجهيز طلبك';
      case 'في الطريق':
        return 'طلبك في الطريق إليك';
      case 'تم التسليم':
        return 'تم تسليم طلبك';
      case 'مكتمل':
        return 'تم إكمال الطلب';
      case 'ملغي':
        return 'تم إلغاء الطلب';
      default:
        return 'حالة الطلب: $status';
    }
  }
}