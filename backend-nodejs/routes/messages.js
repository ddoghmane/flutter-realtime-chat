
const express = require("express");
const router = express.Router();

const Message = require("../models/Message");
const authMiddleware = require("../middleware/auth");

// Toutes les routes de messages nécessitent une authentification.
router.use(authMiddleware);

// Historique global
router.get("/", async (req, res) => {
  try {
    const messages = await Message.find({
      receiver: "global",
    })
      .sort({ createdAt: 1 })
      .limit(200);

    res.json(messages);
  } catch (error) {
    console.error("Erreur historique global :", error);

    res.status(500).json({
      message: "Erreur serveur.",
    });
  }
});

// Historique privé entre l'utilisateur connecté et un autre utilisateur
router.get("/:username", async (req, res) => {
  try {
    const currentUsername = req.user.username;
    const otherUsername = req.params.username;

    const messages = await Message.find({
      $or: [
        {
          sender: currentUsername,
          receiver: otherUsername,
        },
        {
          sender: otherUsername,
          receiver: currentUsername,
        },
      ],
    }).sort({ createdAt: 1 });

    res.json(messages);
  } catch (error) {
    console.error("Erreur historique privé :", error);

    res.status(500).json({
      message: "Erreur serveur.",
    });
  }
});

module.exports = router;
