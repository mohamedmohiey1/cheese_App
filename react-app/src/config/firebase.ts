import { initializeApp } from 'firebase/app';
import { getAuth } from 'firebase/auth';
import { getFirestore } from 'firebase/firestore';
import { getStorage } from 'firebase/storage';
import { getMessaging } from 'firebase/messaging';

// Firebase Configuration (same as Flutter)
const firebaseConfig = {
  apiKey: 'AIzaSyCMgQv6zBt2v3Ghs-en75dmsY-q60LNJfQ',
  authDomain: 'cheese-cc470.firebaseapp.com',
  projectId: 'cheese-cc470',
  storageBucket: 'cheese-cc470.firebasestorage.app',
  messagingSenderId: '934870601898',
  appId: '1:934870601898:web:9f9a6abaa5deeb7bddc0d3',
  measurementId: 'G-2WK0HTG8RF',
};

const app = initializeApp(firebaseConfig);

export const auth = getAuth(app);
export const db = getFirestore(app);
export const storage = getStorage(app);
export const messaging = getMessaging(app);
