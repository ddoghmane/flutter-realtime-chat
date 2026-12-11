
const { test, before, after } = require("node:test");
const assert = require("node:assert/strict");
const mongoose = require("mongoose");
const request = require("supertest");

const TEST_DB_URI = "mongodb://127.0.0.1:27017/realtime_chat_test";

process.env.MONGO_URI = TEST_DB_URI;
process.env.JWT_SECRET = "secret-de-test-pour-realtime-chat";

const app = require("../app");
const User = require("../models/User");

before(async () => {
  await mongoose.connect(TEST_DB_URI);
  await User.init();
  await mongoose.connection.dropDatabase();
});

after(async () => {
  await mongoose.connection.dropDatabase();
  await mongoose.disconnect();
});

test("Inscription : crée un nouvel utilisateur", async () => {
  const response = await request(app)
    .post("/api/auth/register")
    .send({
      username: "testuser",
      password: "password123",
    });

  assert.equal(response.status, 201);
  assert.equal(response.body.message, "Utilisateur créé");

  const user = await User.findOne({ username: "testuser" });

  assert.ok(user);
  assert.notEqual(user.password, "password123");
});

test("Inscription : refuse un utilisateur déjà existant", async () => {
  const response = await request(app)
    .post("/api/auth/register")
    .send({
      username: "testuser",
      password: "password123",
    });

  assert.equal(response.status, 400);
  assert.equal(response.body.message, "Utilisateur déjà existant");
});

test("Connexion : retourne un JWT avec les bons identifiants", async () => {
  const response = await request(app)
    .post("/api/auth/login")
    .send({
      username: "testuser",
      password: "password123",
    });

  assert.equal(response.status, 200);
  assert.equal(response.body.message, "Connexion réussie");
  assert.equal(response.body.username, "testuser");
  assert.ok(response.body.token);
});

test("Connexion : refuse un mauvais mot de passe", async () => {
  const response = await request(app)
    .post("/api/auth/login")
    .send({
      username: "testuser",
      password: "mauvaismotdepasse",
    });

  assert.equal(response.status, 400);
  assert.equal(response.body.message, "Mot de passe incorrect");
});

test("Connexion : refuse un utilisateur inconnu", async () => {
  const response = await request(app)
    .post("/api/auth/login")
    .send({
      username: "utilisateur_inconnu",
      password: "password123",
    });

  assert.equal(response.status, 400);
  assert.equal(response.body.message, "Utilisateur introuvable");
});
