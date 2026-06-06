import React, { createContext, useContext, useEffect, useState } from 'react';
import {
  createUserWithEmailAndPassword,
  signInWithEmailAndPassword,
  signOut,
  sendPasswordResetEmail,
  onAuthStateChanged,
  User as FirebaseUser,
} from 'firebase/auth';
import { auth, db } from '@/config/firebase';
import { doc, getDoc, setDoc, serverTimestamp, updateDoc } from 'firebase/firestore';
import { UserData } from '@/types';

interface AuthContextType {
  currentUser: FirebaseUser | null;
  userData: UserData | null;
  isAdmin: boolean;
  isTrader: boolean;
  isLoading: boolean;
  isUserDataLoaded: boolean;
  
  login: (email: string, password: string, role: 'user' | 'trader') => Promise<void>;
  signup: (email: string, password: string, name: string, phone: string, role: 'user' | 'trader', extra?: any) => Promise<void>;
  logout: () => Promise<void>;
  resetPassword: (email: string) => Promise<void>;
  updateProfile: (name?: string, phone?: string, address?: string) => Promise<void>;
  deleteUserAccount: (userId: string) => Promise<void>;
}

const AuthContext = createContext<AuthContextType | undefined>(undefined);

// Predefined admin emails
const ADMIN_EMAILS = ['ahmedkhalil20056@gmail.com'];

export const AuthProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  const [currentUser, setCurrentUser] = useState<FirebaseUser | null>(null);
  const [userData, setUserData] = useState<UserData | null>(null);
  const [isAdmin, setIsAdmin] = useState(false);
  const [isLoading, setIsLoading] = useState(false);
  const [isUserDataLoaded, setIsUserDataLoaded] = useState(false);

  // Load user data from Firestore
  const loadUserData = async (uid: string) => {
    try {
      setIsLoading(true);
      const userDoc = await getDoc(doc(db, 'users', uid));

      if (userDoc.exists()) {
        const data = userDoc.data() as UserData;
        
        // Check if admin (3 ways)
        const hasAdminField = data.isAdmin === true;
        const hasAdminRole = data.role === 'admin';
        const isPredefinedAdmin = ADMIN_EMAILS.some(
          (email) => email.toLowerCase().trim() === (data.email?.toLowerCase().trim() || '')
        );

        const finalIsAdmin = hasAdminField || hasAdminRole || isPredefinedAdmin;

        // Update Firestore if needed
        if (finalIsAdmin && !hasAdminField) {
          await updateDoc(doc(db, 'users', uid), {
            isAdmin: true,
            role: 'admin',
            adminSince: serverTimestamp(),
            updatedAt: serverTimestamp(),
          });
          data.isAdmin = true;
          data.role = 'admin';
        }

        setUserData({ ...data, uid });
        setIsAdmin(finalIsAdmin);
      } else {
        // Create user document if doesn't exist
        const isPredefinedAdmin = currentUser?.email && ADMIN_EMAILS.some(
          (email) => email.toLowerCase().trim() === currentUser.email!.toLowerCase().trim()
        );

        const newUserData: UserData = {
          uid,
          name: currentUser?.displayName || currentUser?.email?.split('@')[0] || 'User',
          email: currentUser?.email || '',
          phone: '',
          role: isPredefinedAdmin ? 'admin' : 'user',
          isAdmin: isPredefinedAdmin || false,
          createdAt: new Date(),
          lastLogin: new Date(),
        };

        await setDoc(doc(db, 'users', uid), newUserData);
        setUserData(newUserData);
        setIsAdmin(isPredefinedAdmin || false);
      }
    } catch (error) {
      console.error('Error loading user data:', error);
    } finally {
      setIsLoading(false);
      setIsUserDataLoaded(true);
    }
  };

  // Listen to auth state changes
  useEffect(() => {
    const unsubscribe = onAuthStateChanged(auth, async (user) => {
      setCurrentUser(user);
      
      if (user) {
        await loadUserData(user.uid);
      } else {
        setUserData(null);
        setIsAdmin(false);
        setIsUserDataLoaded(true);
      }
    });

    return unsubscribe;
  }, []);

  const login = async (email: string, password: string, role: 'user' | 'trader') => {
    try {
      setIsLoading(true);
      const result = await signInWithEmailAndPassword(auth, email, password);
      
      // Verify role matches
      const userDoc = await getDoc(doc(db, 'users', result.user.uid));
      if (!userDoc.exists()) {
        await signOut(auth);
        throw new Error('User account incomplete');
      }

      const userRole = userDoc.data().role || 'user';
      if (userRole !== role && role !== 'admin') {
        await signOut(auth);
        throw new Error(`Invalid role. Expected ${role}, got ${userRole}`);
      }

      // Update last login
      await updateDoc(doc(db, 'users', result.user.uid), {
        lastLogin: serverTimestamp(),
      });

      await loadUserData(result.user.uid);
    } finally {
      setIsLoading(false);
    }
  };

  const signup = async (
    email: string,
    password: string,
    name: string,
    phone: string,
    role: 'user' | 'trader',
    extra?: any
  ) => {
    try {
      setIsLoading(true);
      const result = await createUserWithEmailAndPassword(auth, email, password);

      const newUserData: UserData = {
        uid: result.user.uid,
        name,
        email,
        phone,
        role,
        isAdmin: ADMIN_EMAILS.some((e) => e.toLowerCase() === email.toLowerCase()),
        createdAt: new Date(),
        lastLogin: new Date(),
        ...(role === 'trader' && { storeName: extra?.storeName, governorate: extra?.governorate }),
      };

      await setDoc(doc(db, 'users', result.user.uid), newUserData);
      
      // Generate discount for new user
      if (role === 'user') {
        const discountCode = generateDiscountCode(8);
        await setDoc(doc(db, 'discounts', result.user.uid), {
          discountCode,
          value: 5,
          userId: result.user.uid,
          used: false,
          createdAt: new Date(),
        });
      }

      await loadUserData(result.user.uid);
    } finally {
      setIsLoading(false);
    }
  };

  const logout = async () => {
    try {
      setIsLoading(true);
      await signOut(auth);
      setUserData(null);
      setIsAdmin(false);
    } finally {
      setIsLoading(false);
    }
  };

  const resetPassword = async (email: string) => {
    try {
      await sendPasswordResetEmail(auth, email);
    } catch (error) {
      console.error('Reset password error:', error);
      throw error;
    }
  };

  const updateProfile = async (name?: string, phone?: string, address?: string) => {
    if (!currentUser) throw new Error('Not authenticated');

    try {
      const updates: any = {};
      if (name) updates.name = name;
      if (phone) updates.phone = phone;
      if (address) updates.address = address;

      await updateDoc(doc(db, 'users', currentUser.uid), updates);
      await loadUserData(currentUser.uid);
    } catch (error) {
      console.error('Update profile error:', error);
      throw error;
    }
  };

  const deleteUserAccount = async (userId: string) => {
    if (!isAdmin) throw new Error('Not authorized');

    try {
      // Implementation similar to Flutter
      // Delete user and related data
    } catch (error) {
      console.error('Delete user error:', error);
      throw error;
    }
  };

  return (
    <AuthContext.Provider
      value={{
        currentUser,
        userData,
        isAdmin,
        isTrader: userData?.role === 'trader' || false,
        isLoading,
        isUserDataLoaded,
        login,
        signup,
        logout,
        resetPassword,
        updateProfile,
        deleteUserAccount,
      }}
    >
      {children}
    </AuthContext.Provider>
  );
};

export const useAuth = () => {
  const context = useContext(AuthContext);
  if (!context) {
    throw new Error('useAuth must be used within AuthProvider');
  }
  return context;
};

// Helper function
function generateDiscountCode(length: number): string {
  const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
  let code = '';
  for (let i = 0; i < length; i++) {
    code += chars.charAt(Math.floor(Math.random() * chars.length));
  }
  return code;
}
