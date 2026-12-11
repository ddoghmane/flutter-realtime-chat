
const { test, before, after } = require("node:test");
const assert = require("node:assert/strict");
const mongoose = require("mongoose");
const jwt = require("jsonwebtoken");
const request = require("supertest");

const TEST_DB_URI =
  "mongodb://127.0.0.1:27017/realtime_chat_messages_test";

process.env.MONGO_URI = TEST_DB_URI;
process.env.JWT_SECRET = "secret-de-test-pour-messages";

const app = require("../app");
const User = require("../models/User");
const Message = require("../models/Message");

let token;

before(async () => {
  await mongoose.connect(TEST_DB_URI);

  await Promise.all([User.init(), Message.init()]);

  await mongoose.connection.dropDatabase();

  await User.create({
    username: "alice",
    password: "motdepasse-hache",
  });

  await User.create({
    username: "bob",
    password: "motdepasse-hache",
  });

  token = jwt.sign(
    {
      id: new mongoose.Types.ObjectId().toString(),
      username: "alice",
    },
    process.env.JWT_SECRET,
    { expiresIn: "1h" }
  );

  await Message.create([
    {
      sender: "alice",
      receiver: "global",
      content: "Bonjour tout le monde !",
    },
    {
      sender: "alice",
      receiver: "bob",
      content: "Salut Bob !",
    },
    {
      sender: "bob",
      receiver: "alice",
      content: "Salut Alice !",
    },
  ]);
});

after(async () => {
  await mongoose.connection.dropDatabase();
  await mongoose.disconnect();
});

test("Messages : refuse l'accès sans token", async () => {
  const response = await request(app).get("/api/messages");

  assert.equal(response.status, 401);
  assert.equal(response.body.message, "Authentification requise.");
});

test("Messages : refuse un token invalide", async () => {
  const response = await request(app)
    .get("/api/messages")
    .set("Authorization", "Bearer faux-token");

  assert.equal(response.status, 401);
  assert.equal(response.body.message, "Jeton invalide ou expiré.");
});

test("Messages : retourne l'historique global avec un JWT valide", async () => {
  const response = await request(app)
    .get("/api/messages")
    .set("Authorization", `Bearer ${token}`);

  assert.equal(response.status, 200);
  assert.equal(response.body.length, 1);
  assert.equal(response.body[0].content, "Bonjour tout le monde !");
});

test("Messages : retourne l'historique privé avec un JWT valide", async () => {
  const response = await request(app)
    .get("/api/messages/bob")
    .set("Authorization", `Bearer ${token}`);

  assert.equal(response.status, 200);
  assert.equal(response.body.length, 2);
  assert.deepEqual(
    response.body.map((message) => message.content).sort(),
    ["Salut Alice !", "Salut Bob !"]
  );
});
