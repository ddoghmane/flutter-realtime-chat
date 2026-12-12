# 💬 Flutter Realtime Chat

Application de messagerie instantanée multiplateforme développée avec **Flutter**, **Node.js**, **Express**, **MongoDB** et **Socket.IO**.

Ce projet permet aux utilisateurs de créer un compte, de se connecter et d'échanger des messages en temps réel, aussi bien dans une discussion globale que dans des conversations privées.

L'objectif est de mettre en pratique le développement Full Stack, l'authentification sécurisée, les communications temps réel et l'intégration d'une application Flutter avec un backend Node.js.

## ✨ Fonctionnalités

### Authentification
- Création de compte utilisateur.
- Connexion et déconnexion.
- Authentification par token JWT.
- Protection des routes nécessitant une authentification.
- Hachage des mots de passe avec bcryptjs.

### Messagerie temps réel
- Chat global entre utilisateurs.
- Conversations privées.
- Envoi et réception instantanés des messages.
- Historique des conversations.
- Liste des utilisateurs connectés.
- Indicateur de saisie « est en train d'écrire ».
- Notifications de nouveaux messages.
- Compteur de messages non lus.
- Suivi de la réception et de la lecture des messages privés.

### Interface utilisateur
- Interface Flutter moderne avec thème sombre violet et bleu.
- Bulles de messages différenciées selon l'expéditeur.
- Navigation entre les conversations.
- Affichage des utilisateurs et de leur présence.
- Interface adaptative selon la taille de l'écran.

## 🖼️ Captures d'écran

### Chat global
![Chat global](screenshots/refonte/chat-global.png)

### Conversation privée et confirmation de lecture
![Conversation privée](screenshots/refonte/conversation-privee.png)

### Notification de message non lu
![Notification de message non lu](screenshots/refonte/messages-non-lus.png)

### Indicateur de saisie en temps réel
![Indicateur de saisie](screenshots/refonte/indicateur-saisie.png)

## 🛠️ Technologies utilisées

| Domaine | Technologies |
|---|---|
| Frontend | Flutter, Dart |
| Interface | Material Design |
| Backend | Node.js, Express |
| Temps réel | Socket.IO |
| Base de données | MongoDB, Mongoose |
| Authentification | JWT, bcryptjs |
| API | REST |
| Tests backend | Node.js Test Runner, Supertest |
| Tests frontend | Flutter Test |
| Gestion de versions | Git, GitHub |

## 🏗️ Architecture

L'application repose sur une architecture client-serveur.

```text
              FLUTTER
          Application cliente
                 |
          API REST / HTTP
                 |
                 v
          NODE.JS / EXPRESS
          Authentification
          Gestion des messages
                 |
                 v
              MONGODB
          Stockage des données


          SOCKET.IO
       Communication temps réel
       Messages et présence
       Indicateurs de saisie
```

## 📂 Structure du projet

```text
flutter-realtime-chat/
│
├── backend-nodejs/
│   ├── server.js
│   ├── package.json
│   └── ...
│
├── flutter_app/
│   ├── lib/
│   │   ├── main.dart
│   │   ├── pages/
│   │   └── services/
│   ├── test/
│   ├── android/
│   ├── ios/
│   └── pubspec.yaml
│
├── screenshots/
│   ├── connexion.png
│   ├── connexion2.png
│   ├── Inscription.png
│   ├── chat.png
│   ├── Chat2.png
│   └── refonte/
│       ├── chat-global.png
│       ├── conversation-privee.png
│       ├── messages-non-lus.png
│       └── indicateur-saisie.png
│
└── README.md
```

## 🚀 Installation et lancement

### Prérequis

- Node.js et npm.
- Flutter et Dart.
- MongoDB.
- Git.

### 1. Cloner le projet

```bash
git clone https://github.com/ddoghmane/flutter-realtime-chat.git

cd flutter-realtime-chat
```

### 2. Configurer le backend

```bash
cd backend-nodejs

npm install
```

Créer un fichier `.env` à partir de cette configuration :

```env
PORT=3000
MONGO_URI=mongodb://127.0.0.1:27017/realtime_chat
JWT_SECRET=remplacer_par_une_cle_secrete_longue_et_aleatoire
```

Remplacer la valeur de `JWT_SECRET` par une clé secrète personnelle et sécurisée.

Vérifier que MongoDB est démarré, puis lancer le serveur :

```bash
npm run dev
```

Le backend démarre sur :

```text
http://localhost:3000
```

Pour lancer le serveur sans nodemon :

```bash
npm start
```

### 3. Lancer l'application Flutter

Dans un autre terminal :

```bash
cd flutter-realtime-chat/flutter_app

flutter pub get

flutter run
```

**Important :** l'adresse du backend configurée dans l'application Flutter doit être accessible depuis l'appareil utilisé. Sur un émulateur Android, `localhost` ne désigne pas la machine hôte ; il faut utiliser l'adresse adaptée à l'environnement.

## 🧪 Tests

### Tests Flutter

Depuis le dossier `flutter_app` :

```bash
flutter analyze

flutter test
```

### Tests backend

Depuis le dossier `backend-nodejs` :

```bash
npm test
```

Les tests backend couvrent notamment l'authentification et les routes de messagerie.

## 🔐 Sécurité

- Les mots de passe sont hachés avec bcryptjs.
- Les routes protégées utilisent des tokens JWT.
- Les variables sensibles sont stockées dans un fichier `.env`.
- Le fichier `.env` ne doit jamais être publié sur GitHub.

## 🎯 Compétences développées

Ce projet m'a permis de travailler sur :

- Le développement d'une application Flutter.
- La création d'une API REST avec Node.js et Express.
- La gestion d'une base de données MongoDB avec Mongoose.
- L'authentification JWT.
- La communication temps réel avec Socket.IO.
- La gestion des conversations privées et globales.
- L'écriture de tests automatisés.
- L'intégration frontend/backend.
- La gestion de versions avec Git et GitHub.

## 👨‍💻 Auteur

**Daoud Doghmane**

GitHub : [@ddoghmane](https://github.com/ddoghmane)

Dépôt du projet : [flutter-realtime-chat](https://github.com/ddoghmane/flutter-realtime-chat)

## 📜 Licence

Projet personnel réalisé dans le cadre de mon apprentissage et de ma progression en développement Full Stack.
