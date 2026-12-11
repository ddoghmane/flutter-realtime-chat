import 'dart:convert';

import 'package:http/http.dart' as http;

import 'auth_service.dart';

class ApiService {
  static const String baseUrl = 'http://localhost:3000';

  final AuthService _authService = AuthService();

  Future<Map<String, String>> _headers() async {
    final token = await _authService.getToken();

    if (token == null || token.isEmpty) {
      throw Exception('Session expirée. Veuillez vous reconnecter.');
    }

    return {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    };
  }

  // Historique du chat global
  Future<List<dynamic>> getMessages() async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/messages'),
      headers: await _headers(),
    );

    return _handleMessagesResponse(response);
  }

  // Historique d'une conversation privée
  Future<List<dynamic>> getPrivateMessages(String username) async {
    final encodedUsername = Uri.encodeComponent(username);

    final response = await http.get(
      Uri.parse('$baseUrl/api/messages/$encodedUsername'),
      headers: await _headers(),
    );

    return _handleMessagesResponse(response);
  }

  // Traitement commun des réponses
  List<dynamic> _handleMessagesResponse(http.Response response) {
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);

      if (data is List) {
        return data;
      }

      throw Exception('Format de messages invalide.');
    }

    if (response.statusCode == 401 || response.statusCode == 403) {
      throw Exception('Accès refusé. Veuillez vous reconnecter.');
    }

    throw Exception(
      'Impossible de récupérer les messages '
      '(HTTP ${response.statusCode}).',
    );
  }
}
