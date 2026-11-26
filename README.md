# 💬 Flutter Realtime Chat

Application de messagerie instantanée développée avec Flutter, Node.js, Express et MongoDB.

Ce projet permet à plusieurs utilisateurs de créer un compte, se connecter et communiquer à travers une interface moderne construite avec Flutter.

---

## ✨ Fonctionnalités

✅ Inscription utilisateur

✅ Connexion utilisateur

✅ Interface Flutter moderne

✅ Messagerie instantanée

✅ Backend Node.js / Express

✅ Stockage MongoDB

✅ Architecture client / serveur

✅ Développement multiplateforme

---

## 📸 Captures d'écran

### Page de connexion

![Connexion](screenshots/connexion.png)

### Connexion alternative

![Connexion 2](screenshots/connexion2.png)

### Création de compte

![Inscription](screenshots/Inscription.png)

### Discussion

![Chat](screenshots/chat.png)

### Conversation

![Conversation](screenshots/Chat2.png)

---

## 🛠 Technologies utilisées

### Frontend

- Flutter
- Dart
- Material Design

### Backend

- Node.js
- Express.js

### Base de données

- MongoDB

---

## 🏗 Architecture

```text
Flutter Application
        │
        ▼
Node.js / Express API
        │
        ▼
MongoDB
```

---

## 📂 Structure du projet

```text
flutter-realtime-chat
│
├── backend-nodejs/
│   ├── server.js
│   ├── package.json
│   └── ...
│
├── flutter_app/
│   ├── lib/
│   ├── android/
│   ├── ios/
│   └── pubspec.yaml
│
├── screenshots/
│   ├── connexion.png
│   ├── connexion2.png
│   ├── Inscription.png
│   ├── chat.png
│   └── Chat2.png
│
└── README.md
```

---

## 🚀 Installation

### Backend Node.js

```bash
cd backend-nodejs

npm install

node server.js
```

Le serveur démarre sur :

```text
http://localhost:3000
```

---

### Frontend Flutter

```bash
cd flutter_app

flutter pub get

flutter run
```

Pour Linux :

```bash
flutter run -d linux
```

---

## 🗄️ MongoDB

Démarrer MongoDB :

```bash
sudo systemctl start mongod
```

Vérifier la connexion :

```bash
mongosh
```

---

## 🎯 Objectifs pédagogiques

Projet réalisé afin de pratiquer :

- Flutter
- Dart
- Node.js
- Express.js
- MongoDB
- APIs REST
- Développement mobile
- Architecture client / serveur
- Git et GitHub

---

## 🚀 Évolutions possibles

- Profils utilisateurs
- Photo de profilcussion
- Messages privés avancés

---

## 👨‍💻 Auteur

Daoud Doghmane

GitHub :

https://github.com/ddoghmane

---

## 📜 Licence

Projet personnel destiné à l'apprentissage du développement mobile et full-stack.
