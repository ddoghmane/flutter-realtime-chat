require("dotenv").config();

const mongoose = require("mongoose");
const http = require("http");
const jwt = require("jsonwebtoken");
const { Server } = require("socket.io");

const app = require("./app");
const Message = require("./models/Message");
const User = require("./models/User");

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

  socket.on("typing", (data) => {
    const receiver = getTypingReceiver(data);

    if (!receiver || !users.has(receiver)) {
      return;
    }

    io.to(`user:${receiver}`).emit("userTyping", {
      sender: username,
    });
  });

  socket.on("stopTyping", (data) => {
    const receiver = getTypingReceiver(data);

    if (!receiver) {
      return;
    }

    io.to(`user:${receiver}`).emit("userStoppedTyping", {
      sender: username,
    });
  });

  // Confirmation de réception d'un message privé.
  socket.on("messageDelivered", async (data) => {
    try {
      const messageId = data?.messageId;

      if (!mongoose.isValidObjectId(messageId)) {
        return;
      }

      const message = await Message.findOneAndUpdate(
        {
          _id: messageId,
          receiver: username,
          deliveredAt: null,
        },
        {
          $set: {
            deliveredAt: new Date(),
          },
        },
        {
          new: true,
        }
      );

      if (!message) return;

      io.to(`user:${message.sender}`).emit(
        "messageStatusUpdated",
        {
          _id: message._id.toString(),
          deliveredAt: message.deliveredAt,
          readAt: message.readAt,
        }
      );
    } catch (error) {
      console.error("Erreur accusé de réception :", error);
    }
  });

  // Marquer comme lus les messages reçus d'un utilisateur.
  socket.on("markConversationRead", async (data) => {
    try {
      const sender =
        typeof data?.sender === "string"
          ? data.sender.trim()
          : "";

      if (!sender || sender === username) {
        return;
      }

      const unreadMessages = await Message.find({
        sender,
        receiver: username,
        readAt: null,
      }).select("_id");

      if (unreadMessages.length === 0) {
        return;
      }

      const readAt = new Date();
      const messageIds = unreadMessages.map((message) => message._id);

      await Message.updateMany(
        {
          _id: { $in: messageIds },
          receiver: username,
          readAt: null,
        },
        {
          $set: {
            deliveredAt: readAt,
            readAt,
          },
        }
      );

      // Informer l'expéditeur de chaque message lu.
      for (const messageId of messageIds) {
        io.to(`user:${sender}`).emit("messageStatusUpdated", {
          _id: messageId.toString(),
          deliveredAt: readAt,
          readAt,
        });
      }
    } catch (error) {
      console.error("Erreur accusé de lecture :", error);
    }
  });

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

      const sender = socket.data.user.username;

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
        deliveredAt: newMessage.deliveredAt,
        readAt: newMessage.readAt,
      };

      if (receiver === "global") {
        io.emit("newPrivateMessage", payload);
      } else {
        io.to(`user:${receiver}`).emit(
          "newPrivateMessage",
          payload
        );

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
    throw new Error("JWT_SECRET manquant.");
  }

  if (!process.env.MONGO_URI) {
    throw new Error("MONGO_URI manquant.");
  }

  try {
    await mongoose.connect(process.env.MONGO_URI);

    console.log("✅ MongoDB connecté");

    server.listen(PORT, () => {
      console.log(`🚀 Serveur lancé sur le port ${PORT}`);
    });

    return server;
  } catch (error) {
    console.error("❌ Erreur de démarrage :", error);
    throw error;
  }
}

// Démarrage uniquement lorsque ce fichier est exécuté directement.
if (require.main === module) {
  startServer().catch(() => {
    process.exit(1);
  });
}

module.exports = {
  app,
  server,
  io,
  startServer,
};
