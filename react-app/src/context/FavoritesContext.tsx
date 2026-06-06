import React, { createContext, useContext, useState, useEffect } from 'react';
import { useAuth } from './AuthContext';
import { db } from '@/config/firebase';
import { doc, getDoc, setDoc } from 'firebase/firestore';

interface FavoritesContextType {
  favorites: Set<string>;
  favoritesCount: number;
  toggleFavorite: (id: string) => void;
  isFavorite: (id: string) => boolean;
  clearFavorites: () => void;
}

const FavoritesContext = createContext<FavoritesContextType | undefined>(undefined);

export const FavoritesProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  const [favorites, setFavorites] = useState<Set<string>>(new Set());
  const { currentUser } = useAuth();

  useEffect(() => {
    if (currentUser) {
      loadFavorites(currentUser.uid);
    }
  }, [currentUser]);

  const loadFavorites = async (userId: string) => {
    try {
      const favDoc = await getDoc(doc(db, 'favorites', userId));
      if (favDoc.exists()) {
        setFavorites(new Set(favDoc.data().items || []));
      }
    } catch (error) {
      console.error('Error loading favorites:', error);
    }
  };

  const saveFavorites = async (newFavorites: Set<string>) => {
    if (!currentUser) return;

    try {
      await setDoc(doc(db, 'favorites', currentUser.uid), {
        items: Array.from(newFavorites),
        updatedAt: new Date(),
      });
    } catch (error) {
      console.error('Error saving favorites:', error);
    }
  };

  const toggleFavorite = (id: string) => {
    setFavorites((prev) => {
      const newFavorites = new Set(prev);
      if (newFavorites.has(id)) {
        newFavorites.delete(id);
      } else {
        newFavorites.add(id);
      }
      saveFavorites(newFavorites);
      return newFavorites;
    });
  };

  const isFavorite = (id: string) => favorites.has(id);
  const favoritesCount = favorites.size;

  const clearFavorites = () => {
    setFavorites(new Set());
    if (currentUser) {
      saveFavorites(new Set());
    }
  };

  return (
    <FavoritesContext.Provider value={{ favorites, favoritesCount, toggleFavorite, isFavorite, clearFavorites }}>
      {children}
    </FavoritesContext.Provider>
  );
};

export const useFavorites = () => {
  const context = useContext(FavoritesContext);
  if (!context) {
    throw new Error('useFavorites must be used within FavoritesProvider');
  }
  return context;
};
