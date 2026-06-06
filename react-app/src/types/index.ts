// User Types
export interface User {
  uid: string;
  name: string;
  email: string;
  phone: string;
  role: 'user' | 'trader' | 'admin';
  isAdmin: boolean;
  createdAt: Date;
  lastLogin: Date;
}

export interface UserData extends User {
  address?: string;
  storeName?: string;
  governorate?: string;
  activity?: string;
  purchasedKilos?: number;
}

// Product Types
export interface Product {
  id: string;
  name: string;
  category: string;
  price: number;
  imageUrl: string;
  discountPercentage: number;
  isAvailable: boolean;
}

// Cart Types
export interface CartItem {
  id: string;
  name: string;
  price: number;
  quantity: number;
  imageUrl: string;
}

// Order Types
export interface OrderItem {
  productId: string;
  name: string;
  price: number;
  quantity: number;
}

export interface Order {
  id: string;
  userId: string;
  items: OrderItem[];
  total: number;
  address: string;
  notes: string;
  paymentMethod: 'نقدي' | 'بطاقة';
  status: 'جديد' | 'قيد التجهيز' | 'في الطريق' | 'تم التسليم' | 'مكتمل' | 'ملغي';
  createdAt: Date;
  updatedAt: Date;
  cancelledAt?: Date;
  cancelledReason?: string;
}

// Discount Types
export interface Discount {
  code: string;
  value: number;
  userId: string;
  used: boolean;
  createdAt: Date;
}

// Notification Types
export interface AdminNotification {
  id: string;
  type: 'new_order' | 'order_cancelled' | 'payment_received';
  title: string;
  message: string;
  orderId?: string;
  read: boolean;
  createdAt: Date;
}
