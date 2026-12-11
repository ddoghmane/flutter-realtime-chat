
require("dotenv").config();

const express = require("express");
const mongoose = require("mongoose");
const cors = require("cors");
const http = require("http");
const jwt = require("jsonwebtoken");
const { Server } = require("socket.io");

const authRoutes = require("./routes/auth");
const messageRoutes = require("./routes/messages");
const Message = require("./models/Message");
const User = require("./models/User");

const app = express();

app.use(cors());
app.use(express.json());

app.use("/api/auth", authRoutes);
app.use("/api/messages", messageRoutes);

app.get("/", (req, res) => {
  res.send("Realtime Chat API");
});

const server = http.createServer(app);

const io = new Server(server, {
  cors: {
    origin: "*",
    methods: ["GET", "POST"],
  },
});

// Authentification JWT de Socket.IO.
io.use((socket, next) => {
  try {
    const token = socket.handshake.auth?.token;

    if (!token) {
      return next(new Error("Authentification requise."));
    }

    if (!process.env.JWT_SECRET) {
      return next(new Error("Configuration serveur invalide."));
    }

    const decoded = jwt.verify(token, process.env.JWT_SECRET);

    if (!decoded.username || !decoded.id) {
      return next(new Error("Identité invalide."));
    }

    socket.data.user = {
      id: decoded.id,
      username: decoded.username,
    };

    next();
  } catch (error) {
    next(new Error("Jeton invalide ou expiré."));
  }
});

// username => ensemble des sockets connectés.
const users = new Map();

function broadcastUsers() {
  io.emit("usersList", Array.from(users.keys()));
}

io.on("connection", (socket) => {
  const username = socket.data.user.username;
  const userRoom = `user:${username}`;

  socket.join(userRoom);

  if (!users.has(username)) {
    users.set(username, new Set());
  }

  users.get(username).add(socket.id);

  console.log(`🟢 ${username} connecté`);

  broadcastUsers();

  // Vérification du destinataire des événements d'écriture.
  function getTypingReceiver(data) {
    const receiver =
      typeof data?.receiver === "string"
        ? data.receiver.trim()
        : "";

    if (
      !receiver ||
      receiver === "global" ||
      receiver === username
    ) {
      return null;
    }

    return receiver;
  }

  // Un utilisateur commence à écrire.
  socket.on("typing", (data) => {
    const receiver = getTypingReceiver(data);

    if (!receiver || !users.has(receiver)) {
      return;
    }

    io.to(`user:${receiver}`).emit("userTyping", {
      sender: username,
    });
  });

  // Un utilisateur arrête d'écrire.
  socket.on("stopTyping", (data) => {
    const receiver = getTypingReceiver(data);

    if (!receiver) {
      return;
    }

    io.to(`user:${receiver}`).emit("userStoppedTyping", {
      sender: username,
    });
  });

  // Envoi d'un message global ou privé.
  socket.on("sendMessage", async (data) => {
    try {
      if (!data || typeof data !== "object") {
        return socket.emit("messageError", "Message invalide.");
      }

      const receiver =
        typeof data.receiver === "string"
          ? data.receiver.trim()
          : "";

      const message =
        typeof data.message === "string"
          ? data.message.trim()
          : "";

      if (!receiver || !message || message.length > 5000) {
        return socket.emit(
          "messageError",
          "Destinataire ou contenu invalide."
        );
      }

      // L'expéditeur est toujours déterminé par le JWT.
      const sender = socket.data.user.username;

      // Vérification du destinataire privé.
      if (receiver !== "global") {
        if (receiver === sender) {
          return socket.emit(
            "messageError",
            "Tu ne peux pas t'envoyer un message à toi-même."
          );
        }

        const recipientExists = await User.exists({
          username: receiver,
        });

        if (!recipientExists) {
          return socket.emit(
            "messageError",
            "Cet utilisateur n'existe pas."
          );
        }
      }

      // Enregistrement MongoDB.
      const newMessage = await Message.create({
        sender,
        receiver,
        content: message,
      });

      const payload = {
        _id: newMessage._id,
        sender,
        receiver,
        content: newMessage.content,
        createdAt: newMessage.createdAt,
      };

      // Diffusion globale.
      if (receiver === "global") {
        io.emit("newPrivateMessage", payload);
      } else {
        // Envoi au destinataire.
        io.to(`user:${receiver}`).emit(
          "newPrivateMessage",
          payload
        );

        // Envoi à toutes les sessions de l'expéditeur.
        io.to(userRoom).emit("newPrivateMessage", payload);
      }

      console.log(`📨 ${sender} -> ${receiver}`);
    } catch (error) {
      console.error("Erreur sauvegarde message :", error);

      socket.emit(
        "messageError",
        "Impossible d'envoyer le message."
      );
    }
  });

  // Déconnexion.
  socket.on("disconnect", () => {
    const connectedSockets = users.get(username);

    if (connectedSockets) {
      connectedSockets.delete(socket.id);

      if (connectedSockets.size === 0) {
        users.delete(username);
      }
    }

    broadcastUsers();

    console.log(`🔴 ${username} déconnecté`);
  });
});

const PORT = process.env.PORT || 3000;

async function startServer() {
  if (!process.env.JWT_SECRET) {
    console.error("❌ JWT_SECRET manquant.");
    process.exit(1);
  }

  try {
    await mongoose.connect(process.env.MONGO_URI);

    console.log("✅ MongoDB connecté");

    server.listen(PORT, () => {
      console.log(`🚀 Serveur lancé sur le port ${PORT}`);
    });
  } catch (error) {
    console.error("❌ Erreur de démarrage :", error);
    process.exit(1);
  }
}

startServer();
