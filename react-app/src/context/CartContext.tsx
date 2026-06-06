import React, { createContext, useContext, useState, useEffect } from 'react';
import { CartItem } from '@/types';
import { useAuth } from './AuthContext';
import { db } from '@/config/firebase';
import { doc, getDoc, setDoc, updateDoc } from 'firebase/firestore';

interface CartContextType {
  items: CartItem[];
  itemCount: number;
  total: number;
  addItem: (id: string, name: string, price: number, imageUrl: string, quantity?: number) => void;
  removeItem: (id: string) => void;
  updateQuantity: (id: string, quantity: number) => void;
  clearCart: () => void;
  isInCart: (id: string) => boolean;
}

const CartContext = createContext<CartContextType | undefined>(undefined);

export const CartProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  const [items, setItems] = useState<CartItem[]>([]);
  const { currentUser } = useAuth();

  // Load cart from Firestore
  useEffect(() => {
    if (currentUser) {
      loadCart(currentUser.uid);
    }
  }, [currentUser]);

  const loadCart = async (userId: string) => {
    try {
      const cartDoc = await getDoc(doc(db, 'carts', userId));
      if (cartDoc.exists()) {
        setItems(cartDoc.data().items || []);
      }
    } catch (error) {
      console.error('Error loading cart:', error);
    }
  };

  const saveCart = async (newItems: CartItem[]) => {
    if (!currentUser) return;

    try {
      await setDoc(doc(db, 'carts', currentUser.uid), {
        items: newItems,
        updatedAt: new Date(),
      });
    } catch (error) {
      console.error('Error saving cart:', error);
    }
  };

  const addItem = (id: string, name: string, price: number, imageUrl: string, quantity = 1) => {
    setItems((prev) => {
      const existing = prev.find((item) => item.id === id);
      const newItems = existing
        ? prev.map((item) => (item.id === id ? { ...item, quantity: item.quantity + quantity } : item))
        : [...prev, { id, name, price, quantity, imageUrl }];

      saveCart(newItems);
      return newItems;
    });
  };

  const removeItem = (id: string) => {
    setItems((prev) => {
      const newItems = prev.filter((item) => item.id !== id);
      saveCart(newItems);
      return newItems;
    });
  };

  const updateQuantity = (id: string, quantity: number) => {
    if (quantity <= 0) {
      removeItem(id);
      return;
    }

    setItems((prev) => {
      const newItems = prev.map((item) => (item.id === id ? { ...item, quantity } : item));
      saveCart(newItems);
      return newItems;
    });
  };

  const clearCart = () => {
    setItems([]);
    if (currentUser) {
      saveCart([]);
    }
  };

  const isInCart = (id: string) => items.some((item) => item.id === id);

  const itemCount = items.reduce((sum, item) => sum + item.quantity, 0);
  const total = items.reduce((sum, item) => sum + item.price * item.quantity, 0);

  return (
    <CartContext.Provider
      value={{
        items,
        itemCount,
        total,
        addItem,
        removeItem,
        updateQuantity,
        clearCart,
        isInCart,
      }}
    >
      {children}
    </CartContext.Provider>
  );
};

export const useCart = () => {
  const context = useContext(CartContext);
  if (!context) {
    throw new Error('useCart must be used within CartProvider');
  }
  return context;
};
