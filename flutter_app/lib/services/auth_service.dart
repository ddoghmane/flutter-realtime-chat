
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AuthService {
  static const String baseUrl = 'http://localhost:3000/api/auth';

  static const String _tokenKey = 'token';
  static const String _usernameKey = 'username';

  /// Inscription d'un nouvel utilisateur.
  Future<Map<String, dynamic>> register(
    String username,
    String password,
  ) async {
    final response = await http.post(
      Uri.parse('$baseUrl/register'),
      headers: {
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'username': username.trim(),
        'password': password,
      }),
    );

    return _handleResponse(response);
  }

  /// Connexion et sauvegarde du JWT.
  Future<Map<String, dynamic>> login(
    String username,
    String password,
  ) async {
    final response = await http.post(
      Uri.parse('$baseUrl/login'),
      headers: {
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'username': username.trim(),
        'password': password,
      }),
    );

    final data = _handleResponse(response);

    final token = data['token'];
    final returnedUsername = data['username'];

    if (token is! String || token.isEmpty) {
      throw Exception('Le serveur n’a pas fourni de jeton JWT.');
    }

    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(_tokenKey, token);

    if (returnedUsername is String) {
      await prefs.setString(_usernameKey, returnedUsername);
    } else {
      await prefs.setString(_usernameKey, username.trim());
    }

    await prefs.setBool('loggedIn', true);

    return data;
  }

  /// Récupération du JWT sauvegardé.
  Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_tokenKey);
  }

  /// Récupération du nom d'utilisateur.
  Future<String?> getUsername() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_usernameKey);
  }

  /// Vérification de la présence d'une session.
  Future<bool> isLoggedIn() async {
    final token = await getToken();
    return token != null && token.isNotEmpty;
  }

  /// Déconnexion et suppression des données de session.
  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.remove(_tokenKey);
    await prefs.remove(_usernameKey);
    await prefs.remove('loggedIn');
  }

  /// Vérification des réponses du serveur.
  Map<String, dynamic> _handleResponse(http.Response response) {
    final dynamic decoded;

    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw Exception('Réponse invalide du serveur.');
    }

    if (decoded is! Map<String, dynamic>) {
      throw Exception('Format de réponse inattendu.');
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        decoded['message'] ?? 'Erreur HTTP ${response.statusCode}',
      );
    }

    return decoded;
  }
}
