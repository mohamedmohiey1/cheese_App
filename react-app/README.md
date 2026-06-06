# 🧀 MO for Cheese - React Web App

Firebase-connected React application rebuilt from Flutter source.

## 🚀 Quick Start

### Installation
```bash
cd react-app
npm install
```

### Development
```bash
npm run dev
```

### Build
```bash
npm run build
```

## 📁 Project Structure

```
src/
├── components/          # Reusable UI components
├── pages/              # Page components (Login, Home, etc.)
├── context/            # React Context for state management
├── services/           # Firebase & API services
├── hooks/              # Custom React hooks
├── types/              # TypeScript type definitions
├── config/             # Firebase configuration
└── App.tsx             # Main app component
```

## 🔑 Key Features

### Authentication
- Email/Password login & signup
- Role-based access (user/trader/admin)
- Admin detection via email or Firestore flag
- Secure password storage & validation

### State Management
- React Context API for Auth, Cart, Favorites
- Real-time Firestore synchronization
- Local persistence with Firestore

### Firestore Schema
- `users/` - User profiles & roles
- `products/` - Product catalog
- `orders/` - Customer orders
- `carts/` - Shopping carts
- `favorites/` - User favorite products
- `discounts/` - User discount codes

## 🎨 UI/UX

- Arabic RTL support
- Responsive design (mobile-first)
- Animated gradients & transitions
- Material Design principles
- Dark mode compatible colors

## 🔐 Security

- Firebase Auth for authentication
- Firestore security rules enforcement
- Role-based access control
- Password strength validation
- Protected routes

## 📦 Dependencies

- **React 18** - UI framework
- **React Router 6** - Navigation
- **Firebase 10** - Backend services
- **TypeScript** - Type safety
- **Vite** - Fast build tool

## Language

- Arabic (العربية) with RTL layout support
