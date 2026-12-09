
const jwt = require("jsonwebtoken");

function authMiddleware(req, res, next) {
  const authHeader = req.headers.authorization;

  if (!authHeader || !authHeader.startsWith("Bearer ")) {
    return res.status(401).json({
      message: "Authentification requise.",
    });
  }

  const token = authHeader.split(" ")[1];

  if (!token) {
    return res.status(401).json({
      message: "Jeton manquant.",
    });
  }

  if (!process.env.JWT_SECRET) {
    console.error("JWT_SECRET n'est pas configuré.");

    return res.status(500).json({
      message: "Erreur de configuration du serveur.",
    });
  }

  try {
    const decoded = jwt.verify(token, process.env.JWT_SECRET);

    req.user = decoded;

    next();
  } catch (error) {
    return res.status(401).json({
      message: "Jeton invalide ou expiré.",
    });
  }
}

module.exports = authMiddleware;
